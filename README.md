# Tata 1mg Business Performance Analysis | SQL

An end-to-end SQL analysis of a health-tech company's three businesses (online pharmacy, home lab tests and doctor consultations), answering 22 business questions and ending with 5 recommendations for leadership.

> **Data note:** this project uses a simulated Tata 1mg dataset (Jan 2025 – Oct 2026) created by Ayushi Jain (@analyticswithayushi) for WsCube Tech's [SQL project live session](https://www.youtube.com/live/bTH7UHtlyOk). It is not real company data and is not affiliated with Tata 1mg.

## Business problem
Tata 1mg's leadership wants a data-backed review of the last two years: where revenue comes from, where operations fail, and how to grow customers across all three businesses.

## Dataset
9 tables, about 1.3 lakh rows

| Table | Rows | What it holds |
| --- | --- | --- |
| orders | 29,998 | Pharmacy orders, delivery type, status, payment mode |
| order_items | 64,736 | Products in each order, stock status, generic switches |
| customers | 5,000 | City, age group, gender, acquisition channel |
| products | 116 | Medicines, category, branded or generic, price |
| lab_bookings | 11,565 | Home lab test bookings and collection status |
| lab_tests | 20 | Test name, category, price |
| phlebotomists | 63 | Sample collection staff by city |
| consultations | 6,000 | Doctor consults by specialty, mode and status |
| cities | 15 | City, state, region |

## Approach
1. Loaded the data into SQL Server. The original script was written for MySQL, so I converted it to T-SQL.
2. Wrote 22 business questions across 6 areas: business overview, pharmacy operations, diagnostics, consultations, customers and cross-business growth.
3. Answered each one with SQL, then wrote one business insight per question.
4. Turned the findings into 5 recommendations.

**SQL skills used:** JOINs (up to 5 tables), CTEs, window functions (DENSE_RANK, LAG, running totals, SUM OVER), CASE WHEN, subqueries, NOT EXISTS, date functions, HAVING

## Key insights
1. Pune's express delivery breaks the 60-minute promise in 28% of orders (3.5x the next worst city), and it is worst during the 6-10 pm rush.
2. During the 2026 dengue season, demand for fever medicines nearly doubled in North India, but Delhi and Gurugram ran out of syrups, ORS and Feverol 650.
3. Customers using all 3 services spend about 6x more, yet only 5.7% of consultations lead to a lab test.
4. Repeat buyers bring 98% of revenue, but 503 regular diabetes buyers did not order in October 2026.
5. About 1 in 6 eligible items are already switched to cheaper generics, saving Rs 7.78 lakh, with diabetes patients saving the most.

## Recommendations
1. Add evening riders in Pune and check its delivery capacity. Target: under 10% late orders, like other cities.
2. Build a seasonal stock plan: from August, increase Fever & Cold stock in North India and follow the wave from Delhi to Jaipur to Lucknow week by week.
3. After every consultation, show a 'recommended tests' suggestion with a small discount, and promote consultations to pharmacy-only buyers.
4. Start automatic refill reminders and a 'Diabetes Care' subscription for chronic patients, and contact these 503 customers now.
5. Run a 'Save with generics' campaign using these real savings numbers, starting with diabetes and cardiac medicines.

## Files
- `tata1mg_analysis.sql` – all 22 questions with queries and insights

## Credits
The dataset and the starting questions come from the WsCube Tech session by Ayushi Jain. Questions 1, 4, 5, 7, 8, 9, 11 and 12 are adapted from the session, and 6, 10, 16, 19 and 20 from its homework. I extended several of them (for example, adding revenue lost in Q8). Questions 2, 3, 13, 14, 15, 17, 18, 21 and 22, the SQL Server conversion, the insights and the recommendations are my own work.

**Author:** Karuna Nikumbh · PGDM Business Analytics, RIIM Pune · [LinkedIn](www.linkedin.com/in/karuna-nikumbh)
