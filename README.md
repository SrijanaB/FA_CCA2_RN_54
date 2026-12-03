# Financial Analytics CCA --- BCB701

**BMS Institute of Technology & Management**\
**Department of Computer Science and Business Systems**\
**Semester VII \| Academic Year 2026--27**

## Project Overview

This project analyses an individually assigned portfolio of five
NSE-listed stocks and one cryptocurrency using Snowflake for cloud-based
data storage and SQL analysis, and Python for statistical analysis,
portfolio simulation, and visualisation.

The analysis covers historical market data from **1 November 2022 to 31
October 2025** and includes data preparation, descriptive statistics,
exploratory analysis, risk measurement, portfolio analytics, anomaly
detection, and conclusions.

## Assignment Details

  Parameter              Value
  ---------------------- ------------------------------------
  Course                 Financial Analytics (BCB701)
  Roll Number            54
  Benchmark              NIFTY 50 (NSEI)
  Cryptocurrency         Solana (SOL_USD)
  Analysis Period        1 November 2022 -- 31 October 2025
  Cloud Data Warehouse   Snowflake
  Python Environment     Google Colab

### Assigned Stock Basket

-   RELIANCE
-   ASIANPAINT
-   TATASTEEL
-   EICHERMOT
-   HAVELLS

### Roll-Number-Based Parameters

  Parameter                                 Assigned Value
  --------------------------------------- ----------------
  Risk-free rate                                      6.4%
  VaR confidence level                                 99%
  VaR holding horizon                               5 days
  Maximum single-stock portfolio weight                50%
  Probability of Default (PD)                           5%
  Recovery rate                                        65%
  Loss Given Default (LGD)                             35%
  Exposure at Default (EAD)                      ₹5,00,000

## Tools and Technologies

-   **Snowflake SQL** --- data loading, cleaning, transformation, and
    financial calculations.
-   **Python** --- statistical analysis, portfolio simulation, and chart
    generation.
-   **Google Colab** --- execution environment for Python analysis.
-   **Pandas and NumPy** --- data manipulation and numerical
    computations.
-   **Matplotlib and SciPy** --- visualisation and statistical
    calculations.
-   **GitHub** --- source-code storage and version control.

## Repository Contents

The repository is intended to contain the following project files:

``` text
Financial-Analytics-CCA/
├── FA_CCA_R54_Analysis.ipynb
├── FA_CCA_R54_Snowflake.sql
├── FA_CCA_R54_Report.pdf
├── all_prices.csv
└── README.md
```

*If a filename differs in the uploaded repository, use the actual
filename shown in GitHub.*

## Project Structure and Scope

### Part A --- Data and Platform

-   Collection and loading of historical data for the assigned stocks,
    NIFTY 50, and cryptocurrency.
-   Creation of the Snowflake warehouse, database, and schema.
-   Verification of instrument-wise row counts.

### Part B --- Cleaning and Preparation

-   Data-quality checks for missing values and duplicate rows.
-   Alignment of instruments to common trading dates.
-   Calculation of daily log returns using SQL window functions.

### Part C --- Descriptive and Distributional Analysis

-   Calculation of mean, median, standard deviation, skewness, and
    kurtosis.
-   Comparison of stock volatility and return distributions.
-   Identification of the stock with the fattest-tailed return
    distribution and the calmest stock by volatility.

### Part D --- Exploratory Analysis and Visualisation

-   Stock-return correlation matrix and heatmap.
-   Base-100 normalised price-performance chart.
-   Candlestick analysis for an assigned stock over a selected month.

### Part E --- Risk Analytics

-   Historical Simulation Value at Risk (VaR).
-   Parametric (Normal) VaR.
-   One-day and five-day VaR calculations.
-   Credit Expected Loss and stressed Expected Loss calculations.
-   Python visualisation of return distributions and VaR cut-offs.

### Part F --- Portfolio Analytics

-   Annualised returns and covariance analysis.
-   Random long-only portfolio simulation subject to the assigned weight
    cap.
-   Minimum-variance and maximum-Sharpe portfolio identification.
-   Stock beta calculations against NIFTY 50.
-   Thirty-day rolling volatility analysis.
-   Risk-based portfolio recommendations.

### Part G --- Advanced Application

-   Detection of daily return outliers using a three-standard-deviation
    threshold.
-   Comparison of SOL_USD with the assigned stock basket.
-   Volatility, skewness, and excess-kurtosis analysis.
-   Reflection on blockchain, on-chain data, and cloud data-platform
    capabilities.

### Part H --- Conclusions and Recommendations

-   Identification of the riskiest and safest stocks based on the
    analysis.
-   Discussion of diversification and portfolio selection.
-   Recommendations for different investor risk profiles.
-   Summary of key risks supported by the project's results.

## Selected Findings

-   **ASIANPAINT** had the lowest annualised volatility among the five
    assigned stocks at **19.00%**.
-   **TATASTEEL** had the highest annualised volatility among the five
    assigned stocks at **27.21%**.
-   **RELIANCE and TATASTEEL** had the highest pairwise correlation at
    **0.435**.
-   **ASIANPAINT and TATASTEEL** had the lowest pairwise correlation at
    **0.186**.
-   The maximum-Sharpe and minimum-variance portfolios were evaluated
    using the assigned **6.4% risk-free rate** and **50% maximum weight
    cap**.
-   **SOL_USD** had annualised volatility of **96.78%** and excess
    kurtosis of **14.967** over its native crypto price series.

## Running the Project

1.  Open the Google Colab notebook included in this repository.
2.  Upload the required CSV data files when prompted by the notebook.
3.  Execute the notebook cells in sequence.
4.  Open Snowflake and execute the SQL statements in the included
    worksheet using the configured database and schema.
5.  Refer to the PDF report for the methodology, outputs, charts,
    interpretations, and conclusions.

The exact input filenames expected by individual notebook cells are
indicated in the notebook. Update file paths if the uploaded filenames
differ.

## Data and Reproducibility

-   The analysis period is **1 November 2022 to 31 October 2025**.
-   The assigned equity basket and numerical parameters are based on
    roll number **54**.
-   SQL queries are provided to document the Snowflake-side data
    preparation and calculations.
-   Python code is provided for portfolio simulation, visualisation, and
    related analysis.

## Academic Declaration

This project was completed as part of the Continuous Comprehensive
Assessment for **Financial Analytics (BCB701)** at BMS Institute of
Technology & Management. The stock basket and numerical parameters used
in the analysis are derived from roll number **54**.

------------------------------------------------------------------------

**Institution:** BMS Institute of Technology & Management\
**Department:** Computer Science and Business Systems\
**Course:** Financial Analytics (BCB701)\
**Academic Year:** 2026--27
