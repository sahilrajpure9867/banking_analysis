-- =====================================================================
-- BANKING CUSTOMER ANALYSIS : ORACLE SQL (basic to advanced)
-- Requires Oracle 12c or later (SQL Developer, SQL*Plus or Live SQL).
-- =====================================================================

-- =====================================================================
-- 0. SETUP
-- =====================================================================

-- Creates the customer table. Column names use underscores instead of spaces.
-- client_id is not a primary key because the data may repeat some IDs (see Q10).
CREATE TABLE customer (
    client_id                VARCHAR2(20),
    name                     VARCHAR2(100),
    age                      NUMBER(3),
    location_id              NUMBER,
    joined_bank              DATE,
    banking_contact          VARCHAR2(100),
    nationality              VARCHAR2(30),
    occupation               VARCHAR2(100),
    fee_structure            VARCHAR2(10),
    loyalty_classification   VARCHAR2(20),
    estimated_income         NUMBER(14,2),
    superannuation_savings   NUMBER(14,2),
    amount_of_credit_cards   NUMBER(3),
    credit_card_balance      NUMBER(14,2),
    bank_loans               NUMBER(14,2),
    bank_deposits            NUMBER(14,2),
    checking_accounts        NUMBER(14,2),
    saving_accounts          NUMBER(14,2),
    foreign_currency_account NUMBER(14,2),
    business_lending         NUMBER(14,2),
    properties_owned         NUMBER(3),
    risk_weighting           NUMBER(3),
    brid                     NUMBER,
    gender_id                NUMBER(2),
    ia_id                    NUMBER
);

-- LOAD DATA: in SQL Developer, right-click the CUSTOMER table > Import Data,
-- choose banking.csv, map the columns, and set the format of
-- JOINED_BANK to DD-MM-YYYY.

-- =====================================================================
-- 1. BASIC QUERIES
-- =====================================================================

-- Q1. View the first 10 rows.
SELECT * FROM customer FETCH FIRST 10 ROWS ONLY;

-- Q2. Count all customers.
SELECT COUNT(*) AS total_customers FROM customer;

-- Q3. Show selected columns only.
SELECT client_id, name, age, occupation FROM customer;

-- Q4. Filter: European customers older than 60.
SELECT name, age, nationality
FROM customer
WHERE nationality = 'European' AND age > 60;

-- Q5. Top 10 customers by estimated income.
SELECT name, occupation, estimated_income
FROM customer
ORDER BY estimated_income DESC
FETCH FIRST 10 ROWS ONLY;

-- Q6. List the different loyalty tiers.
SELECT DISTINCT loyalty_classification FROM customer;

-- Q7. Use IN and BETWEEN: Gold or Platinum customers aged 30 to 45.
SELECT name, age, loyalty_classification
FROM customer
WHERE loyalty_classification IN ('Gold', 'Platinum')
  AND age BETWEEN 30 AND 45;

-- Q8. Pattern search: occupations containing 'Manager'.
SELECT name, occupation
FROM customer
WHERE UPPER(occupation) LIKE '%MANAGER%';

-- Q9. Find rows with a missing income or joining date.
SELECT * FROM customer
WHERE estimated_income IS NULL OR joined_bank IS NULL;

-- Q10. Data quality: client IDs that appear more than once.
SELECT client_id, COUNT(*) AS times
FROM customer
GROUP BY client_id
HAVING COUNT(*) > 1;

-- =====================================================================
-- 2. INTERMEDIATE QUERIES
-- =====================================================================

-- Q11. Overall income summary.
SELECT MIN(estimated_income) AS min_income,
       MAX(estimated_income) AS max_income,
       ROUND(AVG(estimated_income), 2) AS avg_income,
       MEDIAN(estimated_income) AS median_income
FROM customer;

-- Q12. Customers and share of total by nationality.
SELECT nationality,
       COUNT(*) AS customers,
       ROUND(100 * RATIO_TO_REPORT(COUNT(*)) OVER (), 2) AS pct
FROM customer
GROUP BY nationality
ORDER BY customers DESC;

-- Q13. Deposits and loans by fee structure.
SELECT fee_structure,
       SUM(bank_deposits) AS total_deposits,
       SUM(bank_loans) AS total_loans
FROM customer
GROUP BY fee_structure;

-- Q14. Occupations with at least 20 customers (HAVING filters groups).
SELECT occupation,
       COUNT(*) AS customers,
       ROUND(AVG(estimated_income), 2) AS avg_income
FROM customer
GROUP BY occupation
HAVING COUNT(*) >= 20
ORDER BY avg_income DESC;

-- Q15. Income bands using CASE (same limits as the Python notebook).
SELECT CASE
           WHEN estimated_income < 100000 THEN 'low'
           WHEN estimated_income < 300000 THEN 'med'
           ELSE 'high'
       END AS income_band,
       COUNT(*) AS customers
FROM customer
GROUP BY CASE
           WHEN estimated_income < 100000 THEN 'low'
           WHEN estimated_income < 300000 THEN 'med'
           ELSE 'high'
         END;

-- Q16. Customers who joined each year.
SELECT EXTRACT(YEAR FROM joined_bank) AS join_year, COUNT(*) AS customers
FROM customer
GROUP BY EXTRACT(YEAR FROM joined_bank)
ORDER BY join_year;

-- Q17. Years each customer has been with the bank.
SELECT name, joined_bank,
       TRUNC(MONTHS_BETWEEN(SYSDATE, joined_bank) / 12) AS tenure_years
FROM customer;

-- Q18. Subquery: customers earning above the average.
SELECT name, estimated_income
FROM customer
WHERE estimated_income > (SELECT AVG(estimated_income) FROM customer);

-- =====================================================================
-- 3. ADVANCED QUERIES
-- =====================================================================

-- Q19. Correlated subquery: deposits above the average of the same nationality.
SELECT c.name, c.nationality, c.bank_deposits
FROM customer c
WHERE c.bank_deposits > (SELECT AVG(x.bank_deposits)
                         FROM customer x
                         WHERE x.nationality = c.nationality);

-- Q20. JOIN with a CTE: compare each customer with their tier's average.
WITH tier_avg AS (
    SELECT loyalty_classification, AVG(bank_deposits) AS avg_dep
    FROM customer
    GROUP BY loyalty_classification
)
SELECT c.name, c.loyalty_classification, c.bank_deposits,
       ROUND(c.bank_deposits - t.avg_dep, 2) AS difference_from_tier
FROM customer c
JOIN tier_avg t ON t.loyalty_classification = c.loyalty_classification;

-- Q21. Window function: top 3 depositors in each nationality.
SELECT nationality, name, bank_deposits, rnk
FROM (
    SELECT nationality, name, bank_deposits,
           DENSE_RANK() OVER (PARTITION BY nationality
                              ORDER BY bank_deposits DESC) AS rnk
    FROM customer
)
WHERE rnk <= 3;

-- Q22. Running total of new customers by year.
SELECT join_year, customers,
       SUM(customers) OVER (ORDER BY join_year) AS running_total
FROM (
    SELECT EXTRACT(YEAR FROM joined_bank) AS join_year, COUNT(*) AS customers
    FROM customer
    GROUP BY EXTRACT(YEAR FROM joined_bank)
)
ORDER BY join_year;

-- Q23. LAG: change in new customers compared with the previous year on record.
WITH yearly AS (
    SELECT EXTRACT(YEAR FROM joined_bank) AS join_year, COUNT(*) AS customers
    FROM customer
    GROUP BY EXTRACT(YEAR FROM joined_bank)
)
SELECT join_year, customers,
       customers - LAG(customers) OVER (ORDER BY join_year) AS change_from_previous
FROM yearly
ORDER BY join_year;

-- Q24. NTILE: split customers into 4 equal groups by income.
SELECT name, estimated_income,
       NTILE(4) OVER (ORDER BY estimated_income DESC) AS income_quartile
FROM customer;

-- Q25. PIVOT: number of customers by nationality and fee structure.
SELECT *
FROM (SELECT nationality, fee_structure FROM customer)
PIVOT (COUNT(*) FOR fee_structure IN ('High' AS high, 'Mid' AS mid, 'Low' AS low))
ORDER BY nationality;

-- Q26. ROLLUP: deposit totals with subtotals and a grand total.
SELECT nationality, fee_structure, SUM(bank_deposits) AS total_deposits
FROM customer
GROUP BY ROLLUP (nationality, fee_structure);

-- Q27. Debt-to-income ratio: the 20 customers with the heaviest debt.
SELECT name, risk_weighting,
       bank_loans + business_lending + credit_card_balance AS total_debt,
       ROUND((bank_loans + business_lending + credit_card_balance)
             / NULLIF(estimated_income, 0), 2) AS debt_to_income
FROM customer
ORDER BY debt_to_income DESC NULLS LAST
FETCH FIRST 20 ROWS ONLY;

-- Q28. View: a reusable customer summary (useful for Power BI).
CREATE OR REPLACE VIEW vw_customer_summary AS
SELECT client_id, name, nationality, loyalty_classification,
       estimated_income, bank_deposits, risk_weighting,
       bank_loans + business_lending + credit_card_balance AS total_debt
FROM customer;

-- Q29. Index: can speed up searches by nationality on large tables.
CREATE INDEX idx_customer_nationality ON customer (nationality);

-- Q30. PL/SQL procedure: print a summary for one loyalty tier.
CREATE OR REPLACE PROCEDURE tier_summary (p_tier IN VARCHAR2) AS
    v_count    NUMBER;
    v_deposits NUMBER;
BEGIN
    SELECT COUNT(*), NVL(SUM(bank_deposits), 0)
    INTO v_count, v_deposits
    FROM customer
    WHERE loyalty_classification = p_tier;

    DBMS_OUTPUT.PUT_LINE(p_tier || ': ' || v_count ||
                         ' customers, total deposits ' || v_deposits);
END;
/

-- Run the procedure.
SET SERVEROUTPUT ON;
EXEC tier_summary('Gold');

