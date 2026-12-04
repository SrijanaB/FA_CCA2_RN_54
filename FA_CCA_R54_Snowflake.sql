-- SECTION A.1 — Snowflake Setup
CREATE WAREHOUSE IF NOT EXISTS FA_WH
  WAREHOUSE_SIZE = 'XSMALL'
  AUTO_SUSPEND = 60
  AUTO_RESUME = TRUE;

CREATE DATABASE IF NOT EXISTS FA_DB;

CREATE SCHEMA IF NOT EXISTS FA_DB.MARKET;

USE WAREHOUSE FA_WH;
USE DATABASE FA_DB;
USE SCHEMA MARKET;


-- SECTION A.2 — Loaded Row Counts
SELECT
    ticker,
    COUNT(*) AS rows_loaded,
    MIN(trade_date) AS first_date,
    MAX(trade_date) AS last_date
FROM FA_DB.MARKET.ALL_PRICES
GROUP BY ticker
ORDER BY ticker;


-- SECTION A.3 — Duplicate Check
SELECT
    ticker,
    COUNT(*) - COUNT(DISTINCT trade_date) AS duplicates
FROM FA_DB.MARKET.ALL_PRICES
GROUP BY ticker
ORDER BY ticker;


-- SECTION A.4 — Missing-Value Check
SELECT
    ticker,
    COUNT_IF(ticker IS NULL) AS missing_ticker,
    COUNT_IF(trade_date IS NULL) AS missing_date,
    COUNT_IF(open IS NULL) AS missing_open,
    COUNT_IF(high IS NULL) AS missing_high,
    COUNT_IF(low IS NULL) AS missing_low,
    COUNT_IF(close IS NULL) AS missing_close,
    COUNT_IF(volume IS NULL) AS missing_volume
FROM FA_DB.MARKET.ALL_PRICES
GROUP BY ticker
ORDER BY ticker;


-- SECTION B.2 — Clean and Align Prices
CREATE OR REPLACE TABLE FA_DB.MARKET.CLEAN_PRICES AS

WITH dedup AS (
    SELECT *
    FROM FA_DB.MARKET.ALL_PRICES
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY ticker, trade_date
        ORDER BY trade_date
    ) = 1
),

cal AS (
    SELECT DISTINCT trade_date
    FROM dedup
    WHERE ticker = 'NSEI'
),

tk AS (
    SELECT DISTINCT ticker
    FROM dedup
),

grid AS (
    SELECT tk.ticker, cal.trade_date
    FROM tk
    CROSS JOIN cal
)

SELECT
    g.ticker,
    g.trade_date,
    d.close AS close_raw,

    LAST_VALUE(d.close) IGNORE NULLS OVER (
        PARTITION BY g.ticker
        ORDER BY g.trade_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS close,

    IFF(d.close IS NULL, 1, 0) AS was_filled

FROM grid g
LEFT JOIN dedup d
    ON d.ticker = g.ticker
    AND d.trade_date = g.trade_date;


-- SECTION B.3 — Daily Log Returns
CREATE OR REPLACE VIEW FA_DB.MARKET.RETURNS AS
SELECT
    ticker,
    trade_date,
    close,
    LN(
        close / LAG(close) OVER (
            PARTITION BY ticker
            ORDER BY trade_date
        )
    ) AS log_ret
FROM FA_DB.MARKET.CLEAN_PRICES;

-- SECTION B.3 — Return Row Counts
SELECT
    ticker,
    COUNT(*) AS total_rows,
    COUNT(log_ret) AS valid_returns,
    COUNT_IF(log_ret IS NULL) AS null_returns
FROM FA_DB.MARKET.RETURNS
GROUP BY ticker
ORDER BY ticker;


-- SECTION B.4 — Cleaning Summary
SELECT
    c.ticker,
    a.rows_before,
    a.rows_before - a.distinct_dates AS duplicates_removed,
    SUM(c.was_filled) AS gaps_filled,
    COUNT(*) AS rows_after
FROM FA_DB.MARKET.CLEAN_PRICES c
JOIN (
    SELECT
        ticker,
        COUNT(*) AS rows_before,
        COUNT(DISTINCT trade_date) AS distinct_dates
    FROM FA_DB.MARKET.ALL_PRICES
    GROUP BY ticker
) a
ON c.ticker = a.ticker
GROUP BY
    c.ticker,
    a.rows_before,
    a.distinct_dates
ORDER BY c.ticker;


-- SECTION C.1 — Stock Descriptive Statistics
SELECT
    ticker,
    ROUND(AVG(log_ret)*100, 4) AS mean_pct,
    ROUND(MEDIAN(log_ret)*100, 4) AS median_pct,
    ROUND(STDDEV(log_ret)*100, 4) AS vol_daily_pct,
    ROUND(STDDEV(log_ret)*SQRT(252)*100, 2) AS vol_annual_pct,
    ROUND(SKEW(log_ret), 3) AS skewness,
    ROUND(KURTOSIS(log_ret), 3) AS excess_kurtosis,
    ROUND(MIN(log_ret)*100, 2) AS worst_day_pct,
    ROUND(MAX(log_ret)*100, 2) AS best_day_pct
FROM FA_DB.MARKET.RETURNS
WHERE log_ret IS NOT NULL
AND ticker IN (
    'RELIANCE',
    'ASIANPAINT',
    'TATASTEEL',
    'EICHERMOT',
    'HAVELLS'
)
GROUP BY ticker
ORDER BY vol_daily_pct DESC;


-- SECTION C.2 — ASIANPAINT Daily Returns
SELECT
    trade_date,
    log_ret
FROM FA_DB.MARKET.RETURNS
WHERE ticker = 'ASIANPAINT'
AND log_ret IS NOT NULL
ORDER BY trade_date;

-- SECTION D.1 — Correlation Matrix
CREATE OR REPLACE VIEW FA_DB.MARKET.V_CORR AS
SELECT
    a.ticker AS stock_1,
    b.ticker AS stock_2,
    ROUND(CORR(a.log_ret, b.log_ret), 3) AS correlation
FROM FA_DB.MARKET.RETURNS a
JOIN FA_DB.MARKET.RETURNS b
    ON a.trade_date = b.trade_date
WHERE a.ticker IN (
    'RELIANCE', 'ASIANPAINT', 'TATASTEEL',
    'EICHERMOT', 'HAVELLS'
)
AND b.ticker IN (
    'RELIANCE', 'ASIANPAINT', 'TATASTEEL',
    'EICHERMOT', 'HAVELLS'
)
AND a.log_ret IS NOT NULL
AND b.log_ret IS NOT NULL
GROUP BY a.ticker, b.ticker;

-- SECTION D.1 — Correlation Results
SELECT *
FROM FA_DB.MARKET.V_CORR
ORDER BY stock_1, stock_2;

-- SECTION D.1 — Ranked Correlations
SELECT
    stock_1,
    stock_2,
    correlation
FROM FA_DB.MARKET.V_CORR
WHERE stock_1 < stock_2
  AND stock_1 IN (
      'RELIANCE', 'ASIANPAINT', 'TATASTEEL',
      'EICHERMOT', 'HAVELLS'
  )
  AND stock_2 IN (
      'RELIANCE', 'ASIANPAINT', 'TATASTEEL',
      'EICHERMOT', 'HAVELLS'
  )
ORDER BY correlation DESC;

-- SECTION D.1 — Correlation Results
SELECT *
FROM FA_DB.MARKET.V_CORR
ORDER BY STOCK_1, STOCK_2;

-- SECTION D.2 — Base-100 Price Index
CREATE OR REPLACE VIEW fa_db.market.v_norm100 AS

SELECT
    ticker,
    trade_date,
    100 * close /
    FIRST_VALUE(close) OVER (
        PARTITION BY ticker
        ORDER BY trade_date
    ) AS idx100

FROM fa_db.market.clean_prices;

-- SECTION D.2 — Base-100 Performance Summary
SELECT
    n.ticker,
    MIN_BY(c.close, c.trade_date) AS start_price,
    MAX_BY(c.close, c.trade_date) AS end_price,

    ROUND(MAX_BY(n.idx100, n.trade_date), 1)
        AS ending_index,

    ROUND(MAX_BY(n.idx100, n.trade_date) - 100, 1)
        AS total_return_pct

FROM fa_db.market.v_norm100 n

JOIN fa_db.market.clean_prices c
    ON n.ticker = c.ticker
    AND n.trade_date = c.trade_date

WHERE n.ticker IN (
    'ASIANPAINT',
    'EICHERMOT',
    'HAVELLS',
    'RELIANCE',
    'TATASTEEL',
    'NSEI'
)

GROUP BY n.ticker
ORDER BY n.ticker;

-- SECTION D.2 — Base-100 Chart Data
SELECT
    ticker,
    trade_date,
    ROUND(idx100, 4) AS idx100

FROM fa_db.market.v_norm100

WHERE ticker IN (
    'ASIANPAINT',
    'EICHERMOT',
    'HAVELLS',
    'RELIANCE',
    'TATASTEEL',
    'NSEI'
)

ORDER BY trade_date, ticker;


-- SECTION D.3 — Largest Daily Price Moves
SELECT
    ticker,
    trade_date,
    ROUND((EXP(log_ret) - 1) * 100, 2) AS daily_return_pct,
    ROUND(ABS((EXP(log_ret) - 1) * 100), 2) AS absolute_move_pct
FROM fa_db.market.returns
WHERE ticker IN (
    'ASIANPAINT',
    'EICHERMOT',
    'HAVELLS',
    'RELIANCE',
    'TATASTEEL'
)
AND log_ret IS NOT NULL
ORDER BY absolute_move_pct DESC
LIMIT 10;

-- SECTION D.3 — TATASTEEL Candlestick Data
SELECT
    trade_date,
    open,
    high,
    low,
    close,
    volume
FROM fa_db.market.all_prices
WHERE ticker = 'TATASTEEL'
AND trade_date BETWEEN '2024-06-01' AND '2024-06-30'
ORDER BY trade_date;

-- SECTION E.1 — Historical Simulation VaR
SELECT
    ticker,

    -PERCENTILE_CONT(0.01)
        WITHIN GROUP (ORDER BY log_ret) * 100
        AS hs_var_1d_pct,

    -PERCENTILE_CONT(0.01)
        WITHIN GROUP (ORDER BY log_ret) * 1000000
        AS hs_var_1d_inr,

    -PERCENTILE_CONT(0.01)
        WITHIN GROUP (ORDER BY log_ret) * 1000000 * SQRT(5)
        AS hs_var_5d_inr

FROM fa_db.market.returns
WHERE ticker IN (
    'RELIANCE', 'ASIANPAINT', 'TATASTEEL',
    'EICHERMOT', 'HAVELLS'
)
AND log_ret IS NOT NULL
GROUP BY ticker
ORDER BY hs_var_1d_inr DESC;

-- SECTION E.2 — Parametric VaR
SELECT
    ticker,
    AVG(log_ret) AS mu,
    STDDEV(log_ret) AS sigma,

    -(AVG(log_ret) - 2.326 * STDDEV(log_ret))
        * 1000000 AS param_var_1d_inr,

    -(AVG(log_ret) - 2.326 * STDDEV(log_ret))
        * 1000000 * SQRT(5) AS param_var_5d_inr

FROM fa_db.market.returns

WHERE ticker IN (
    'RELIANCE',
    'ASIANPAINT',
    'TATASTEEL',
    'EICHERMOT',
    'HAVELLS'
)
AND log_ret IS NOT NULL

GROUP BY ticker
ORDER BY param_var_1d_inr DESC;

-- SECTION E.4 — Credit Expected Loss
SELECT
    0.05 AS original_pd,
    0.35 AS lgd,
    500000 AS ead,

    0.05 * 0.35 * 500000 AS expected_loss,

    0.15 AS stressed_pd,

    0.15 * 0.35 * 500000 AS stressed_expected_loss;

-- SECTION E.4 — Base and Stressed Expected Loss
    WITH scenarios AS (
    SELECT
        'Base case' AS scenario,
        0.05 AS pd,
        0.35 AS lgd,
        500000 AS ead

    UNION ALL

    SELECT
        'Stressed (PD x 3)',
        0.15,
        0.35,
        500000
),

results AS (
    SELECT
        scenario,
        pd,
        lgd,
        ead,
        pd * lgd * ead AS expected_loss,
        pd * lgd * 100 AS el_pct_ead
    FROM scenarios
)

SELECT
    scenario,
    pd * 100 AS pd_pct,
    lgd * 100 AS lgd_pct,
    ead,
    expected_loss,
    el_pct_ead
FROM results

UNION ALL

SELECT
    'Change',
    10,
    NULL,
    NULL,
    17500,
    3.50

ORDER BY
    CASE
        WHEN scenario = 'Base case' THEN 1
        WHEN scenario = 'Stressed (PD x 3)' THEN 2
        ELSE 3
    END;

-- SECTION F.1 — Portfolio Returns Export
    SELECT
    trade_date,
    ticker,
    log_ret
FROM fa_db.market.returns
WHERE ticker IN (
    'RELIANCE',
    'ASIANPAINT',
    'TATASTEEL',
    'EICHERMOT',
    'HAVELLS'
)
AND log_ret IS NOT NULL
ORDER BY trade_date, ticker;

-- SECTION F.1 — Annualised Returns and Volatility
SELECT
    ticker,
    ROUND(AVG(log_ret) * 252 * 100, 2) AS ann_return_pct,
    ROUND(STDDEV(log_ret) * SQRT(252) * 100, 2) AS ann_vol_pct
FROM fa_db.market.returns
WHERE log_ret IS NOT NULL
AND ticker IN (
    'RELIANCE',
    'ASIANPAINT',
    'TATASTEEL',
    'EICHERMOT',
    'HAVELLS'
)
GROUP BY ticker
ORDER BY ticker;

-- SECTION F.2 — Annualised Covariance Pairs
SELECT
    a.ticker AS stock_1,
    b.ticker AS stock_2,
    ROUND(COVAR_SAMP(a.log_ret, b.log_ret) * 252, 6) AS ann_cov
FROM fa_db.market.returns a
JOIN fa_db.market.returns b
    ON a.trade_date = b.trade_date
WHERE a.ticker IN (
    'RELIANCE', 'ASIANPAINT', 'TATASTEEL',
    'EICHERMOT', 'HAVELLS'
)
AND b.ticker IN (
    'RELIANCE', 'ASIANPAINT', 'TATASTEEL',
    'EICHERMOT', 'HAVELLS'
)
GROUP BY a.ticker, b.ticker
ORDER BY stock_1, stock_2;

-- SECTION F.2 — Annualised Covariance Matrix
SELECT *
FROM (
    SELECT
        a.ticker AS stock_1,
        b.ticker AS stock_2,
        COVAR_SAMP(a.log_ret, b.log_ret) * 252 AS ann_cov
    FROM fa_db.market.returns a
    JOIN fa_db.market.returns b
        ON a.trade_date = b.trade_date
    WHERE a.ticker IN (
        'RELIANCE', 'ASIANPAINT', 'TATASTEEL',
        'EICHERMOT', 'HAVELLS'
    )
    AND b.ticker IN (
        'RELIANCE', 'ASIANPAINT', 'TATASTEEL',
        'EICHERMOT', 'HAVELLS'
    )
    GROUP BY a.ticker, b.ticker
)
PIVOT (
    MAX(ann_cov)
    FOR stock_2 IN (
        'ASIANPAINT',
        'EICHERMOT',
        'HAVELLS',
        'RELIANCE',
        'TATASTEEL'
    )
)
ORDER BY stock_1;

-- SECTION E.4 — Credit Loss Scenario Table
WITH scenarios AS (
    SELECT
        'Base case' AS scenario,
        0.05 AS pd,
        0.35 AS lgd,
        500000 AS ead

    UNION ALL

    SELECT
        'Stressed (PD x 3)',
        0.15,
        0.35,
        500000
),

results AS (
    SELECT
        scenario,
        pd,
        lgd,
        ead,
        pd * lgd * ead AS expected_loss,
        pd * lgd * 100 AS el_pct_ead
    FROM scenarios
)

SELECT
    scenario,
    pd * 100 AS pd_pct,
    lgd * 100 AS lgd_pct,
    ead,
    expected_loss,
    el_pct_ead
FROM results

UNION ALL

SELECT
    'Change',
    10,
    NULL,
    NULL,
    17500,
    3.50

ORDER BY
    CASE
        WHEN scenario = 'Base case' THEN 1
        WHEN scenario = 'Stressed (PD x 3)' THEN 2
        ELSE 3
    END;

-- SECTION F.1 — Return and Risk Summary
    SELECT
    ticker AS stock,

    ROUND(AVG(log_ret) * 252 * 100, 2)
        AS annualised_return_pct,

    ROUND(STDDEV(log_ret) * SQRT(252) * 100, 2)
        AS annualised_volatility_pct,

    ROUND(
        (AVG(log_ret) * 252) /
        (STDDEV(log_ret) * SQRT(252)),
        2
    ) AS return_risk

FROM fa_db.market.returns

WHERE log_ret IS NOT NULL
AND ticker IN (
    'RELIANCE',
    'ASIANPAINT',
    'TATASTEEL',
    'EICHERMOT',
    'HAVELLS'
)

GROUP BY ticker
ORDER BY ticker;


-- SECTION F.3 — Portfolio Simulation Returns
SELECT
    trade_date,
    ticker,
    log_ret
FROM fa_db.market.returns
WHERE ticker IN (
    'RELIANCE',
    'ASIANPAINT',
    'TATASTEEL',
    'EICHERMOT',
    'HAVELLS'
)
AND log_ret IS NOT NULL
ORDER BY trade_date, ticker;


-- SECTION F.4 — Beta vs NIFTY 50
CREATE OR REPLACE VIEW FA_DB.MARKET.V_BETA AS
SELECT
    s.TICKER,
    ROUND(REGR_SLOPE(s.LOG_RET, m.LOG_RET), 3) AS BETA,
    ROUND(CORR(s.LOG_RET, m.LOG_RET), 3) AS CORR_WITH_NIFTY
FROM FA_DB.MARKET.RETURNS s
JOIN FA_DB.MARKET.RETURNS m
    ON s.TRADE_DATE = m.TRADE_DATE
WHERE m.TICKER = 'NSEI'
  AND s.TICKER IN (
      'RELIANCE',
      'ASIANPAINT',
      'TATASTEEL',
      'EICHERMOT',
      'HAVELLS'
  )
  AND s.LOG_RET IS NOT NULL
  AND m.LOG_RET IS NOT NULL
GROUP BY s.TICKER;

-- SECTION F.4 — Beta Results
SELECT *
FROM FA_DB.MARKET.V_BETA
ORDER BY BETA DESC;

-- SECTION F.5 — Rolling Volatility Summary
WITH rv AS (
    SELECT
        trade_date,
        STDDEV(log_ret) OVER (
            ORDER BY trade_date
            ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
        ) * SQRT(252) * 100 AS v,
        ROW_NUMBER() OVER (ORDER BY trade_date) AS rn
    FROM FA_DB.MARKET.RETURNS
    WHERE ticker = 'TATASTEEL'
      AND log_ret IS NOT NULL
)
SELECT
    ROUND(MIN(v), 2) AS min_vol,
    ROUND(MAX(v), 2) AS max_vol,
    MAX_BY(trade_date, v) AS peak_date
FROM rv
WHERE rn >= 30;


-- SECTION F.5 — Daily Rolling Volatility
SELECT
    trade_date,
    ticker,
    STDDEV(log_ret) OVER (
        ORDER BY trade_date
        ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
    ) * SQRT(252) * 100 AS roll_vol_30_ann_pct
FROM FA_DB.MARKET.RETURNS
WHERE ticker = 'TATASTEEL'
  AND log_ret IS NOT NULL
ORDER BY trade_date;


-- SECTION G.1 — Three-Sigma Outlier Days
WITH stock_stats AS (
    SELECT
        ticker,
        AVG(log_ret) AS mean_return,
        STDDEV(log_ret) AS std_return
    FROM FA_DB.MARKET.RETURNS
    WHERE log_ret IS NOT NULL
      AND ticker IN (
          'RELIANCE',
          'ASIANPAINT',
          'TATASTEEL',
          'EICHERMOT',
          'HAVELLS'
      )
    GROUP BY ticker
)

SELECT
    r.ticker,
    r.trade_date,
    ROUND(r.log_ret * 100, 2) AS return_pct,
    ROUND(
        (r.log_ret - s.mean_return) / s.std_return,
        2
    ) AS z_score

FROM FA_DB.MARKET.RETURNS r
JOIN stock_stats s
    ON r.ticker = s.ticker

WHERE r.log_ret IS NOT NULL
  AND ABS((r.log_ret - s.mean_return) / s.std_return) > 3

ORDER BY r.ticker, r.trade_date;


-- SECTION G.1 — Outlier Counts per Stock
WITH stock_stats AS (
    SELECT
        ticker,
        AVG(log_ret) AS mean_return,
        STDDEV(log_ret) AS std_return,
        COUNT(log_ret) AS total_days
    FROM FA_DB.MARKET.RETURNS
    WHERE log_ret IS NOT NULL
      AND ticker IN (
          'RELIANCE',
          'ASIANPAINT',
          'TATASTEEL',
          'EICHERMOT',
          'HAVELLS'
      )
    GROUP BY ticker
),

outliers AS (
    SELECT
        r.ticker,
        COUNT(*) AS outlier_days,
        COUNT_IF(r.log_ret > s.mean_return + 3 * s.std_return) AS up_days,
        COUNT_IF(r.log_ret < s.mean_return - 3 * s.std_return) AS down_days,
        ROUND(MAX(s.total_days) * 0.0027, 1) AS expected_under_normal
    FROM FA_DB.MARKET.RETURNS r
    JOIN stock_stats s
        ON r.ticker = s.ticker
    WHERE r.log_ret IS NOT NULL
      AND ABS((r.log_ret - s.mean_return) / s.std_return) > 3
    GROUP BY r.ticker
)

SELECT *
FROM outliers
ORDER BY outlier_days DESC;


-- SECTION G.3 — TATASTEEL Returns for Anomaly Chart
SELECT
    TRADE_DATE,
    TICKER,
    LOG_RET
FROM FA_DB.MARKET.RETURNS
WHERE TICKER = 'TATASTEEL'
  AND LOG_RET IS NOT NULL
ORDER BY TRADE_DATE;


-- SECTION G.1 — Most Extreme Outlier Days
WITH stats AS (
    SELECT
        TICKER,
        AVG(LOG_RET) AS MEAN_RET,
        STDDEV(LOG_RET) AS STD_RET
    FROM FA_DB.MARKET.RETURNS
    WHERE LOG_RET IS NOT NULL
    GROUP BY TICKER
)
SELECT
    r.TRADE_DATE,
    r.TICKER,
    ROUND(r.LOG_RET * 100, 2) AS RETURN_PCT,
    ROUND((r.LOG_RET - s.MEAN_RET) / s.STD_RET, 2) AS Z_SCORE
FROM FA_DB.MARKET.RETURNS r
JOIN stats s ON r.TICKER = s.TICKER
WHERE ABS((r.LOG_RET - s.MEAN_RET) / s.STD_RET) > 3
ORDER BY ABS((r.LOG_RET - s.MEAN_RET) / s.STD_RET) DESC
LIMIT 10;


-- SECTION G.2 — SOL_USD Return Statistics
WITH c AS (
    SELECT
        TRADE_DATE,
        LN(CLOSE / LAG(CLOSE) OVER (ORDER BY TRADE_DATE)) AS LOG_RET
    FROM FA_DB.MARKET.ALL_PRICES
    WHERE TICKER = 'SOL_USD'
)
SELECT
    COUNT(LOG_RET) AS N_DAYS,
    ROUND(STDDEV(LOG_RET) * 100, 3) AS VOL_DAILY_PCT,
    ROUND(STDDEV(LOG_RET) * SQRT(365) * 100, 2) AS VOL_ANNUAL_PCT,
    ROUND(SKEW(LOG_RET), 3) AS SKEWNESS,
    ROUND(KURTOSIS(LOG_RET), 3) AS EXCESS_KURTOSIS,
    ROUND(MIN(LOG_RET) * 100, 2) AS WORST_DAY_PCT,
    ROUND(MAX(LOG_RET) * 100, 2) AS BEST_DAY_PCT
FROM c
WHERE LOG_RET IS NOT NULL;


-- SECTION G.2 — Stock and NIFTY Return Statistics
SELECT
    TICKER,
    COUNT(LOG_RET) AS N_DAYS,
    ROUND(STDDEV(LOG_RET) * 100, 3) AS VOL_DAILY_PCT,
    ROUND(STDDEV(LOG_RET) * SQRT(252) * 100, 2) AS VOL_ANNUAL_PCT,
    ROUND(SKEW(LOG_RET), 3) AS SKEWNESS,
    ROUND(KURTOSIS(LOG_RET), 3) AS EXCESS_KURTOSIS,
    ROUND(MIN(LOG_RET) * 100, 2) AS WORST_DAY_PCT,
    ROUND(MAX(LOG_RET) * 100, 2) AS BEST_DAY_PCT
FROM FA_DB.MARKET.RETURNS
WHERE TICKER IN (
    'RELIANCE',
    'ASIANPAINT',
    'TATASTEEL',
    'EICHERMOT',
    'HAVELLS',
    'NSEI'
)
AND LOG_RET IS NOT NULL
GROUP BY TICKER
ORDER BY TICKER;


-- SECTION G.2 — Crypto and ASIANPAINT Returns Export
WITH crypto_returns AS (
    SELECT
        TRADE_DATE,
        'SOL_USD' AS TICKER,
        LN(CLOSE / LAG(CLOSE) OVER (ORDER BY TRADE_DATE)) AS LOG_RET
    FROM FA_DB.MARKET.ALL_PRICES
    WHERE TICKER = 'SOL_USD'
),
stock_returns AS (
    SELECT
        TRADE_DATE,
        TICKER,
        LOG_RET
    FROM FA_DB.MARKET.RETURNS
    WHERE TICKER = 'ASIANPAINT'
      AND LOG_RET IS NOT NULL
)
SELECT TRADE_DATE, TICKER, LOG_RET
FROM crypto_returns
WHERE LOG_RET IS NOT NULL

UNION ALL

SELECT TRADE_DATE, TICKER, LOG_RET
FROM stock_returns

ORDER BY TRADE_DATE, TICKER;


-- SECTION E.2 — EICHERMOT Returns for VaR Chart
SELECT
    TRADE_DATE,
    TICKER,
    LOG_RET
FROM FA_DB.MARKET.RETURNS
WHERE TICKER = 'EICHERMOT'
  AND LOG_RET IS NOT NULL
ORDER BY TRADE_DATE;
