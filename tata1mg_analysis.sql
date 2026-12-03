/* =====================================================================
   TATA 1MG BUSINESS PERFORMANCE ANALYSIS (SQL Server)
   Author : Karuna Nikumbh | PGDM Business Analytics, RIIM Pune
   Tools  : Microsoft SQL Server 2022, SSMS (T-SQL)
   Data   : Simulated Tata 1mg dataset (Jan 2025 - Oct 2026), 9 tables,
            ~1.3 lakh rows. Created by @analyticswithayushi (WsCube Tech).
            Not real company data. Not affiliated with Tata 1mg.

   BUSINESS CONTEXT
   Tata 1mg runs three businesses on one app: an online pharmacy,
   home lab tests (diagnostics) and online doctor consultations.
   The leadership team wants a data-backed review of FY 2025-26:
   where revenue comes from, where operations fail, and how to
   grow customers across all three businesses.

   OBJECTIVES
   1. Measure business performance and growth trends
   2. Find operational problems in delivery, stock and lab collection
   3. Understand customers: who they are, who returns, who leaves
   4. Find cross-business growth opportunities
   5. Give 5 clear recommendations to leadership

   STRUCTURE
   Section A - Business overview          (Q1  - Q4)
   Section B - Pharmacy operations        (Q5  - Q9)
   Section C - Diagnostics (lab tests)    (Q10 - Q13)
   Section D - Doctor consultations       (Q14 - Q15)
   Section E - Customer analysis          (Q16 - Q20)
   Section F - Cross-business growth      (Q21 - Q22)
   Each question: business question -> why it matters -> query -> insight
   ===================================================================== */

USE tata1mg_db;


/* =====================================================================
   SECTION A - BUSINESS OVERVIEW
   ===================================================================== */

/* Q1. What did the business deliver in October 2026?
   Total orders, delivered orders, revenue, AOV and % of orders lost
   to cancellations or returns.
   Why it matters: a one-line health check leadership reads first.       */

-- Query:
SELECT
    COUNT(*) AS total_orders,
    SUM(CASE WHEN order_status = 'Delivered' THEN 1 ELSE 0 END) AS delivered_orders,
    SUM(CASE WHEN order_status = 'Delivered' THEN order_value ELSE 0 END) AS revenue,
    ROUND(AVG(CASE WHEN order_status = 'Delivered' THEN order_value END), 2) AS aov,
    ROUND(100.0 * SUM(CASE WHEN order_status <> 'Delivered' THEN 1 ELSE 0 END)
          / COUNT(*), 2) AS lost_orders_pct
FROM orders
WHERE order_datetime >= '2026-10-01'
  AND order_datetime <  '2026-11-01';

-- Insight:
-- In October 2026 we got 1,800 orders and earned Rs 18.97 lakh, with an
-- average order of Rs 1,144. About 8 in every 100 orders (7.9%) were
-- cancelled or returned, so that money never came in.


/* Q2. How has pharmacy revenue moved month by month?
   Show monthly revenue, month-on-month growth % and a running total.
   Why it matters: shows growth, seasonality and slow months.            */

-- Query:
WITH monthly AS (
    SELECT DATEFROMPARTS(YEAR(order_datetime), MONTH(order_datetime), 1) AS month_start,
           SUM(order_value) AS revenue
    FROM orders
    WHERE order_status = 'Delivered'
    GROUP BY DATEFROMPARTS(YEAR(order_datetime), MONTH(order_datetime), 1)
)
SELECT
    month_start,
    revenue,
    ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY month_start))
          / LAG(revenue) OVER (ORDER BY month_start), 2) AS mom_growth_pct,
    SUM(revenue) OVER (ORDER BY month_start ROWS UNBOUNDED PRECEDING) AS running_total
FROM monthly
ORDER BY month_start;

-- Insight:
-- Monthly revenue grew from Rs 11.9 lakh (Jan 2025) to Rs 18.97 lakh (Oct
-- 2026), up 59%. October 2026 was the best month ever (+14.7%). The only
-- big fall was September 2026 (-6%), which is also when key fever medicines were out of stock in North India (see Q8). 
-- Worth checking if the two are linked.


/* Q3. How much revenue does each business bring?
   Compare pharmacy (Delivered orders), diagnostics (Collected bookings)
   and consultations (Completed consults): revenue and % share.
   Why it matters: shows which business the company depends on.          */

-- Query:
WITH business_revenue AS (
    SELECT 'Pharmacy' AS business, SUM(order_value) AS revenue
    FROM orders WHERE order_status = 'Delivered'
    UNION ALL
    SELECT 'Diagnostics', SUM(booking_amount)
    FROM lab_bookings WHERE collection_status = 'Collected'
    UNION ALL
    SELECT 'Consultations', SUM(fee)
    FROM consultations WHERE consult_status = 'Completed'
)
SELECT
    business,
    revenue,
    ROUND(100.0 * revenue / SUM(revenue) OVER (), 2) AS pct_share
FROM business_revenue
ORDER BY revenue DESC;

-- Insight:
-- Pharmacy brings 77% of all revenue (Rs 3.26 crore). Lab tests bring 16%
-- and doctor consultations only 6%. The company depends heavily on
-- medicine sales.


/* Q4. Which cities drive the business?
   Top 10 cities by orders and revenue, with % share of all orders.
   Why it matters: guides warehouse and marketing spend by city.          */

-- Query:
SELECT TOP 10
    c.city_name,
    COUNT(*) AS orders,
    SUM(CASE WHEN o.order_status = 'Delivered' THEN o.order_value ELSE 0 END) AS revenue,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_share_orders
FROM orders o
JOIN customers cu ON cu.customer_id = o.customer_id
JOIN cities c     ON c.city_id = cu.city_id
GROUP BY c.city_name
ORDER BY orders DESC;

-- Insight:
-- Delhi, Bengaluru and Mumbai together bring 45% of all orders. Delhi
-- alone gives 16.7% of orders and Rs 53.6 lakh of revenue. The top 3
-- cities matter most for warehouses and marketing.


/* =====================================================================
   SECTION B - PHARMACY OPERATIONS
   ===================================================================== */

/* Q5. Is the 60-minute express delivery promise kept in every city?
   % of express orders delivered after 60 minutes, by city.
   Why it matters: late express orders hurt trust and app ratings.       */

-- Query:
WITH express AS (
    SELECT c.city_name,
           DATEDIFF(SECOND, o.order_datetime, o.delivered_datetime) / 60 AS mins
    FROM orders o
    JOIN customers cu ON cu.customer_id = o.customer_id
    JOIN cities c     ON c.city_id = cu.city_id
    WHERE o.delivery_type = 'Express'
      AND o.delivered_datetime IS NOT NULL
)
SELECT
    city_name,
    COUNT(*) AS express_orders,
    SUM(CASE WHEN mins > 60 THEN 1 ELSE 0 END) AS late_orders,
    ROUND(100.0 * SUM(CASE WHEN mins > 60 THEN 1 ELSE 0 END) / COUNT(*), 2) AS late_pct,
    ROUND(AVG(mins * 1.0), 1) AS avg_minutes
FROM express
GROUP BY city_name
ORDER BY late_pct DESC;

-- Insight:
-- Pune is the clear problem: 28% of its express orders arrive after 60
-- minutes, while every other city is between 6% and 8%. Pune also takes
-- the longest on average (54 min vs about 41 min elsewhere). This is a
-- Pune problem, not a national one.


/* Q6. In the worst city, at what time of day do express delays happen?
   Average delivery minutes and % late by hour of the order.
   Why it matters: tells ops WHEN to add riders, not just where.         */

-- Query:
WITH pune_express AS (
    SELECT DATEPART(HOUR, o.order_datetime) AS order_hour,
           DATEDIFF(SECOND, o.order_datetime, o.delivered_datetime) / 60 AS mins
    FROM orders o
    JOIN customers cu ON cu.customer_id = o.customer_id
    JOIN cities c     ON c.city_id = cu.city_id
    WHERE c.city_name = 'Pune'
      AND o.delivery_type = 'Express'
      AND o.delivered_datetime IS NOT NULL
)
SELECT
    order_hour,
    COUNT(*) AS express_orders,
    ROUND(AVG(mins * 1.0), 1) AS avg_minutes,
    ROUND(100.0 * SUM(CASE WHEN mins > 60 THEN 1 ELSE 0 END) / COUNT(*), 2) AS late_pct
FROM pune_express
GROUP BY order_hour
HAVING COUNT(*) >= 20          -- ignore hours with very few orders
ORDER BY avg_minutes DESC;

-- Insight:
-- In Pune, delays are worst in the evening rush. Orders placed between 6
-- pm and 10 pm take about 56-58 minutes on average and 36-42% of them are
-- late. Adding riders in Pune for evening hours would fix most of the
-- problem.


/* Q7. Was the 2026 Fever & Cold spike national or regional?
   Sep-Oct 2026 vs Sep-Oct 2025 sales by region, with YoY growth %.
   Why it matters: decides whether to stock up everywhere or in one region. */

-- Query:
WITH season AS (
    SELECT c.region,
        SUM(CASE WHEN YEAR(o.order_datetime) = 2025
                 THEN oi.quantity * oi.unit_price ELSE 0 END) AS sales_2025,
        SUM(CASE WHEN YEAR(o.order_datetime) = 2026
                 THEN oi.quantity * oi.unit_price ELSE 0 END) AS sales_2026
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    JOIN products p     ON p.product_id = oi.product_id
    JOIN customers cu   ON cu.customer_id = o.customer_id
    JOIN cities c       ON c.city_id = cu.city_id
    WHERE p.category = 'Fever & Cold'
      AND oi.item_status = 'Fulfilled'
      AND o.order_status = 'Delivered'
      AND MONTH(o.order_datetime) IN (9, 10)
    GROUP BY c.region
)
SELECT
    region,
    sales_2025,
    sales_2026,
    ROUND(100.0 * (sales_2026 - sales_2025) / NULLIF(sales_2025, 0), 1) AS yoy_growth_pct
FROM season
ORDER BY yoy_growth_pct DESC;

-- Insight:
-- The Fever & Cold spike was mainly a North India story. North sales
-- almost doubled (+98.5%) compared with last year, while other regions
-- grew 25-46%. Extra fever stock should go to the North first next season.


/* Q8. Which products ran out of stock, where, and what did it cost?
   Out-of-stock items by product and city: orders affected, units lost
   and estimated revenue lost (quantity x unit_price).
   Why it matters: lost sales are a supply problem, not a demand problem. */

-- Query:
SELECT TOP 15
    c.city_name,
    p.product_name,
    p.category,
    COUNT(DISTINCT oi.order_id)       AS orders_affected,
    SUM(oi.quantity)                  AS units_lost,
    SUM(oi.quantity * oi.unit_price)  AS revenue_lost
FROM order_items oi
JOIN orders o     ON o.order_id = oi.order_id
JOIN products p   ON p.product_id = oi.product_id
JOIN customers cu ON cu.customer_id = o.customer_id
JOIN cities c     ON c.city_id = cu.city_id
WHERE oi.item_status = 'Out of Stock'
GROUP BY c.city_name, p.product_name, p.category
HAVING COUNT(DISTINCT oi.order_id) >= 5
ORDER BY revenue_lost DESC;

-- Insight:
-- Fever & Cold medicines ran out most often in Delhi and Gurugram: Koflin
-- DX Syrup alone was missing in 20 Delhi orders, followed by ORS and
-- Feverol 650. In total, out-of-stock items cost about Rs 4.5 lakh of
-- sales across 860 orders. Customers wanted to buy; we simply had no
-- stock.


/* Q9. Do customers switch to cheaper generics, and how much do they save?
   By category: % of items switched to a generic and total savings.
   Why it matters: evidence for a "Save with generics" campaign.         */

-- Query:
SELECT
    bought.category,
    COUNT(*) AS total_items,
    SUM(CASE WHEN oi.substituted_from_product_id IS NOT NULL THEN 1 ELSE 0 END) AS switched_items,
    ROUND(100.0 * SUM(CASE WHEN oi.substituted_from_product_id IS NOT NULL THEN 1 ELSE 0 END)
          / COUNT(*), 2) AS switched_pct,
    COALESCE(ROUND(SUM((original.selling_price - oi.unit_price) * oi.quantity), 2), 0) AS customer_savings
FROM order_items oi
JOIN products bought
  ON bought.product_id = oi.product_id
LEFT JOIN products original
  ON original.product_id = oi.substituted_from_product_id
WHERE oi.item_status = 'Fulfilled'
GROUP BY bought.category
ORDER BY customer_savings DESC;

-- Insight:
-- About 1 in 6 items (15-19%) in Diabetes, Digestive, Cardiac, Pain Relief
-- and Fever & Cold were switched to a cheaper generic. Customers saved Rs
-- 7.78 lakh in total, and diabetes patients saved the most (Rs 2.75 lakh).
-- This is strong proof for a 'Save with generics' campaign.


/* =====================================================================
   SECTION C - DIAGNOSTICS (LAB TESTS)
   ===================================================================== */

/* Q10. Which lab tests earn the most, and which fail most often?
   By test: bookings, revenue, and % Missed or Rescheduled.
   Why it matters: a missed collection is lost revenue and an angry customer. */

-- Query:
SELECT
    t.test_name,
    t.test_category,
    COUNT(*) AS bookings,
    SUM(CASE WHEN b.collection_status = 'Collected' THEN b.booking_amount ELSE 0 END) AS revenue,
    ROUND(100.0 * SUM(CASE WHEN b.collection_status IN ('Missed', 'Rescheduled') THEN 1 ELSE 0 END)
          / COUNT(*), 2) AS failed_pct
FROM lab_bookings b
JOIN lab_tests t ON t.test_id = b.test_id
GROUP BY t.test_name, t.test_category
ORDER BY failed_pct DESC;

-- Insight:
-- Vitamin D and the Full Body Checkup packages earn the most among lab
-- tests. But the Full Body Checkup Basic also fails the most: 16% of its
-- bookings were missed or rescheduled. Fixing collection for this one
-- high-value test would save the most revenue.


/* Q11. How did the 2026 dengue wave spread across cities?
   Weekly Fever Panel bookings per city since Aug 2026; flag weeks that
   grew more than 50% over the previous week (min 15 bookings).
   Why it matters: if the wave moves city to city, staff can move ahead of it. */

-- Query:
WITH weekly AS (
    SELECT c.city_name,
           DATEPART(ISO_WEEK, b.booking_datetime) AS iso_week,
           COUNT(*) AS bookings
    FROM lab_bookings b
    JOIN lab_tests t      ON t.test_id = b.test_id
    JOIN phlebotomists ph ON ph.phlebotomist_id = b.phlebotomist_id
    JOIN cities c         ON c.city_id = ph.city_id
    WHERE t.test_category = 'Fever Panel'
      AND b.booking_datetime >= '2026-08-01'
    GROUP BY c.city_name, DATEPART(ISO_WEEK, b.booking_datetime)
),
wow AS (
    SELECT *,
           LAG(bookings) OVER (PARTITION BY city_name ORDER BY iso_week) AS prev_week
    FROM weekly
)
SELECT
    city_name,
    iso_week,
    prev_week,
    bookings,
    ROUND(100.0 * (bookings - prev_week) / prev_week, 1) AS wow_growth_pct
FROM wow
WHERE bookings >= 15
  AND bookings > 1.5 * prev_week
ORDER BY iso_week, city_name;

-- Insight:
-- The dengue wave moved from city to city, one week apart: Delhi (week 38)
-- -> Jaipur (week 39) -> Lucknow (week 40). Next season, staff and test
-- kits can be moved to the next city before the wave arrives.


/* Q12. Who are the top 3 phlebotomists in each city?
   Rank by collected samples, ties included; show missed count too.
   Why it matters: rewards top staff and shows who needs support.        */

-- Query:
WITH perf AS (
    SELECT c.city_name,
           ph.phlebotomist_name,
           SUM(CASE WHEN b.collection_status = 'Collected' THEN 1 ELSE 0 END) AS collected,
           SUM(CASE WHEN b.collection_status = 'Missed'    THEN 1 ELSE 0 END) AS missed
    FROM lab_bookings b
    JOIN phlebotomists ph ON ph.phlebotomist_id = b.phlebotomist_id
    JOIN cities c         ON c.city_id = ph.city_id
    GROUP BY c.city_name, ph.phlebotomist_id, ph.phlebotomist_name
),
ranked AS (
    SELECT *,
           DENSE_RANK() OVER (PARTITION BY city_name ORDER BY collected DESC) AS rnk
    FROM perf
)
SELECT city_name, rnk, phlebotomist_name, collected, missed
FROM ranked
WHERE rnk <= 3
ORDER BY city_name, rnk;

-- Insight:
-- Every city has clear top performers. Gurpreet Yadav (Ahmedabad)
-- collected the most samples (250). Delhi has a tie at rank 2, which is
-- why DENSE_RANK was used: no one is left out of the awards.


/* Q13. Do cities have enough phlebotomists for their demand?
   Bookings per phlebotomist by city, and the missed-collection % there.
   Why it matters: overloaded staff miss collections; tells HR where to hire. */

-- Query:
WITH staff AS (
    SELECT city_id, COUNT(*) AS phlebotomists
    FROM phlebotomists
    GROUP BY city_id
),
workload AS (
    SELECT ph.city_id,
           COUNT(*) AS bookings,
           SUM(CASE WHEN b.collection_status = 'Missed' THEN 1 ELSE 0 END) AS missed
    FROM lab_bookings b
    JOIN phlebotomists ph ON ph.phlebotomist_id = b.phlebotomist_id
    GROUP BY ph.city_id
)
SELECT
    c.city_name,
    s.phlebotomists,
    w.bookings,
    ROUND(1.0 * w.bookings / s.phlebotomists, 1) AS bookings_per_phlebotomist,
    ROUND(100.0 * w.missed / w.bookings, 2)      AS missed_pct
FROM cities c
JOIN staff s    ON s.city_id = c.city_id
JOIN workload w ON w.city_id = c.city_id
ORDER BY bookings_per_phlebotomist DESC;

-- Insight:
-- Lucknow has only 2 phlebotomists, each handling 265 bookings, the
-- heaviest load of any city. Surprisingly, heavy load does not mean more
-- missed collections: Noida has the highest missed rate (8.2%) with a
-- medium load. Lucknow needs more staff; Noida needs a process check.


/* =====================================================================
   SECTION D - DOCTOR CONSULTATIONS
   ===================================================================== */

/* Q14. Which specialties are most in demand, and which get cancelled?
   By specialty: consultations, revenue, cancellation %.
   Why it matters: shows which doctors to add and where the experience fails. */

-- Query:
SELECT
    specialty,
    COUNT(*) AS consultations,
    SUM(CASE WHEN consult_status = 'Completed' THEN fee ELSE 0 END) AS revenue,
    ROUND(100.0 * SUM(CASE WHEN consult_status = 'Cancelled' THEN 1 ELSE 0 END)
          / COUNT(*), 2) AS cancel_pct
FROM consultations
GROUP BY specialty
ORDER BY consultations DESC;

-- Insight:
-- General Physician is the most booked specialty (40% of all
-- consultations). Paediatrics has the highest cancellation rate (10.2%,
-- versus 6-8% for others). Parents of sick children may need faster doctor
-- availability.


/* Q15. Does the consultation mode (Audio, Video, Chat) affect completion?
   Completion % and average fee by mode.
   Why it matters: helps decide which mode to promote in the app.        */

-- Query:
SELECT
    consult_mode,
    COUNT(*) AS consultations,
    ROUND(100.0 * SUM(CASE WHEN consult_status = 'Completed' THEN 1 ELSE 0 END)
          / COUNT(*), 2) AS completion_pct,
    ROUND(AVG(fee), 2) AS avg_fee
FROM consultations
GROUP BY consult_mode
ORDER BY completion_pct DESC;

-- Insight:
-- Audio, Video and Chat all complete about 92-93% of consultations, so the
-- mode does not change much. Chat is slightly lower (91.9%). The app can
-- promote whichever mode is cheapest to run.


/* =====================================================================
   SECTION E - CUSTOMER ANALYSIS
   ===================================================================== */

/* Q16. Which acquisition channel brings the most valuable customers?
   By channel: customers, % who ordered, average order value,
   revenue per customer.
   Why it matters: shows where the marketing budget works best.          */

-- Query:
WITH customer_value AS (
    SELECT cu.customer_id,
           cu.acquisition_channel,
           COUNT(o.order_id)  AS delivered_orders,
           SUM(o.order_value) AS revenue
    FROM customers cu
    LEFT JOIN orders o
           ON o.customer_id = cu.customer_id
          AND o.order_status = 'Delivered'
    GROUP BY cu.customer_id, cu.acquisition_channel
)
SELECT
    acquisition_channel,
    COUNT(*) AS customers,
    ROUND(100.0 * SUM(CASE WHEN delivered_orders > 0 THEN 1 ELSE 0 END)
          / COUNT(*), 2) AS pct_who_ordered,
    ROUND(SUM(revenue) / NULLIF(SUM(delivered_orders), 0), 2) AS avg_order_value,
    ROUND(SUM(COALESCE(revenue, 0)) / COUNT(*), 2) AS revenue_per_customer
FROM customer_value
GROUP BY acquisition_channel
ORDER BY revenue_per_customer DESC;

-- Insight:
-- Corporate customers are the most valuable (Rs 6,808 revenue per
-- customer), and Organic customers the least (Rs 6,291). Referral
-- customers are the most likely to place an order (87.8%). Still, the gap
-- between channels is small (about 8%).


/* Q17. What share of customers come back?
   One-time vs repeat customers (2+ delivered orders) and the revenue
   share of each group.
   Why it matters: repeat customers are cheaper to keep than new ones are to win. */

-- Query:
WITH customer_orders AS (
    SELECT customer_id,
           COUNT(*)         AS delivered_orders,
           SUM(order_value) AS revenue
    FROM orders
    WHERE order_status = 'Delivered'
    GROUP BY customer_id
)
SELECT
    CASE WHEN delivered_orders = 1 THEN 'One-time' ELSE 'Repeat (2+)' END AS customer_type,
    COUNT(*) AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_customers,
    SUM(revenue) AS revenue,
    ROUND(100.0 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 2) AS pct_revenue
FROM customer_orders
GROUP BY CASE WHEN delivered_orders = 1 THEN 'One-time' ELSE 'Repeat (2+)' END;

-- Insight:
-- 85% of customers who ordered came back and ordered again, and these
-- repeat customers bring 98% of pharmacy revenue. One-time buyers bring
-- almost nothing. Keeping customers matters far more than winning new
-- ones.


/* Q18. Does a small group of customers bring most of the revenue?
   Rank customers by revenue; what % of revenue comes from the top 20%?
   Why it matters: the Pareto (80/20) rule decides who gets loyalty offers. */

-- Query:
WITH customer_revenue AS (
    SELECT customer_id, SUM(order_value) AS revenue
    FROM orders
    WHERE order_status = 'Delivered'
    GROUP BY customer_id
),
groups AS (
    SELECT revenue,
           NTILE(5) OVER (ORDER BY revenue DESC) AS customer_group   -- 1 = top 20%
    FROM customer_revenue
)
SELECT
    customer_group,
    COUNT(*) AS customers,
    SUM(revenue) AS revenue,
    ROUND(100.0 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 2) AS pct_revenue
FROM groups
GROUP BY customer_group
ORDER BY customer_group;

-- Insight:
-- The top 20% of customers bring 54% of revenue, and the bottom 20% bring
-- only 2%. It is not a strict 80/20 rule, but the top group clearly
-- deserves loyalty benefits like free delivery or refill reminders.


/* Q19. Which chronic patients are we losing?
   Customers who bought Diabetes medicines 3+ times but ordered nothing
   in October 2026.
   Why it matters: chronic patients are the most loyal buyers; a missed
   refill is an early churn signal.                                      */

-- Query:
WITH diabetes_buyers AS (
    SELECT o.customer_id,
           COUNT(DISTINCT o.order_id) AS diabetes_orders,
           MAX(o.order_datetime)      AS last_diabetes_order
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    JOIN products p     ON p.product_id = oi.product_id
    WHERE p.category = 'Diabetes'
      AND o.order_status = 'Delivered'
      AND oi.item_status = 'Fulfilled'
    GROUP BY o.customer_id
    HAVING COUNT(DISTINCT o.order_id) >= 3
)
SELECT
    d.customer_id,
    cu.customer_name,
    c.city_name,
    d.diabetes_orders,
    CAST(d.last_diabetes_order AS DATE) AS last_diabetes_order
FROM diabetes_buyers d
JOIN customers cu ON cu.customer_id = d.customer_id
JOIN cities c     ON c.city_id = cu.city_id
WHERE NOT EXISTS (
    SELECT 1
    FROM orders o2
    WHERE o2.customer_id = d.customer_id
      AND o2.order_datetime >= '2026-10-01'
      AND o2.order_datetime <  '2026-11-01'
)
ORDER BY d.diabetes_orders DESC;

-- Insight:
-- 503 regular diabetes buyers (3 or more orders) did not order anything in
-- October 2026. These are monthly-refill customers, so missing a month is
-- an early sign they may have moved to another pharmacy. They should get a
-- refill reminder or offer right away.


/* Q20. Is Cash on Delivery riskier than online payment?
   Cancellation and return % by payment mode.
   Why it matters: if COD fails more, nudge customers to UPI.            */

-- Query:
SELECT
    payment_mode,
    COUNT(*) AS orders,
    ROUND(100.0 * SUM(CASE WHEN order_status = 'Cancelled' THEN 1 ELSE 0 END)
          / COUNT(*), 2) AS cancelled_pct,
    ROUND(100.0 * SUM(CASE WHEN order_status = 'Returned' THEN 1 ELSE 0 END)
          / COUNT(*), 2) AS returned_pct
FROM orders
GROUP BY payment_mode
ORDER BY cancelled_pct DESC;

-- Insight:
-- Cash on Delivery is not riskier: COD orders are cancelled 4.6% of the
-- time, almost the same as Card (4.6%) and UPI (4.3%). Wallet has the
-- highest cancellation rate (5.2%). There is no need to push customers
-- away from COD.


/* =====================================================================
   SECTION F - CROSS-BUSINESS GROWTH
   ===================================================================== */

/* Q21. How many customers use more than one of the three businesses?
   Count customers using 1, 2 or all 3 services, and the average total
   spend of each group.
   Why it matters: multi-service customers are worth more; shows the
   cross-sell opportunity.                                               */

-- Query:
WITH pharmacy AS (
    SELECT customer_id, SUM(order_value) AS spend
    FROM orders WHERE order_status = 'Delivered'
    GROUP BY customer_id
),
labs AS (
    SELECT customer_id, SUM(booking_amount) AS spend
    FROM lab_bookings WHERE collection_status = 'Collected'
    GROUP BY customer_id
),
consults AS (
    SELECT customer_id, SUM(fee) AS spend
    FROM consultations WHERE consult_status = 'Completed'
    GROUP BY customer_id
),
customer_usage AS (
    SELECT cu.customer_id,
           CASE WHEN ph.customer_id IS NOT NULL THEN 1 ELSE 0 END
         + CASE WHEN lb.customer_id IS NOT NULL THEN 1 ELSE 0 END
         + CASE WHEN cn.customer_id IS NOT NULL THEN 1 ELSE 0 END AS services_used,
           COALESCE(ph.spend, 0) + COALESCE(lb.spend, 0) + COALESCE(cn.spend, 0) AS total_spend
    FROM customers cu
    LEFT JOIN pharmacy ph ON ph.customer_id = cu.customer_id
    LEFT JOIN labs lb     ON lb.customer_id = cu.customer_id
    LEFT JOIN consults cn ON cn.customer_id = cu.customer_id
)
SELECT
    services_used,
    COUNT(*) AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_customers,
    ROUND(AVG(total_spend), 2) AS avg_total_spend
FROM customer_usage
GROUP BY services_used
ORDER BY services_used;

-- Insight:
-- 42% of customers use all three services (medicines, lab tests and
-- consultations), and they spend about 6 times more (Rs 14,657) than
-- customers using only one service (Rs 2,422). Getting single-service
-- customers to try a second service is the biggest growth opportunity.


/* Q22. Do consultations lead to lab tests?
   Of customers with a completed consultation, what % booked a lab test
   within 7 days after it?
   Why it matters: if consults lead to tests, the app can suggest tests
   right after a consult.                                                */

-- Query:
WITH consult_followup AS (
    SELECT con.consult_id,
           con.specialty,
           CASE WHEN EXISTS (
                    SELECT 1
                    FROM lab_bookings b
                    WHERE b.customer_id = con.customer_id
                      AND b.booking_datetime >= con.consult_datetime
                      AND b.booking_datetime <  DATEADD(DAY, 7, con.consult_datetime)
                ) THEN 1 ELSE 0 END AS booked_lab_in_7_days
    FROM consultations con
    WHERE con.consult_status = 'Completed'
)
SELECT
    COALESCE(specialty, 'ALL SPECIALTIES') AS specialty,
    COUNT(*) AS completed_consults,
    SUM(booked_lab_in_7_days) AS followed_by_lab_test,
    ROUND(100.0 * SUM(booked_lab_in_7_days) / COUNT(*), 2) AS conversion_pct
FROM consult_followup
GROUP BY ROLLUP (specialty)
ORDER BY GROUPING(specialty), conversion_pct DESC;

-- Insight:
-- Only 5.7% of completed consultations lead to a lab test within 7 days.
-- Dermatology converts the best (6.6%) and Cardiology the worst (4.8%).
-- Suggesting relevant tests right after a consultation could grow lab
-- revenue.


/* =====================================================================
   KEY FINDINGS AND RECOMMENDATIONS
   (based on the 22 analyses above)
   ===================================================================== */

-- Finding 1:
--   Pune's express delivery breaks the 60-minute promise in 28% of orders
--   (3.5x the next worst city), and it is worst during the 6-10 pm rush.
-- Recommendation 1:
--   Add evening riders in Pune and check its
--   delivery capacity. Target: under 10% late orders, like other cities.

-- Finding 2:
--   During the 2026 dengue season, demand for fever medicines nearly
--   doubled in North India, but Delhi and Gurugram ran out of syrups, ORS
--   and Feverol 650.
-- Recommendation 2:
--   Build a seasonal stock plan: from August, increase Fever & Cold stock
--   in North India and follow the wave from Delhi to Jaipur to Lucknow
--   week by week.

-- Finding 3:
--   Customers using all 3 services spend about 6x more, yet only 5.7% of
--   consultations lead to a lab test.
-- Recommendation 3:
--   After every consultation, show a 'recommended tests' suggestion with a
--   small discount, and promote consultations to pharmacy-only buyers.

-- Finding 4:
--   Repeat buyers bring 98% of revenue, but 503 regular diabetes buyers
--   did not order in October 2026.
-- Recommendation 4:
--   Start automatic refill reminders and a 'Diabetes Care' subscription
--   for chronic patients, and contact these 503 customers now.

-- Finding 5:
--   About 1 in 6 eligible items are already switched to cheaper generics, saving Rs 7.78
--   lakh, with diabetes patients saving the most.
-- Recommendation 5:
--   Run a 'Save with generics' campaign using these real savings numbers,
--   starting with diabetes and cardiac medicines.