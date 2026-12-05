## Power Query Operations – Completed

| # | Operation | Description |
|---|---|---|
| 1 | Rename Columns | Renamed columns to report-friendly names |
| 2 | Remove Technical Columns | Removed unnecessary technical and audit columns |
| 3 | State Mapping | Converted state codes into full state names using a helper query |
| 4 | Trim & Proper Case | Standardized city names and removed extra spaces |
| 5 | Conditional Column | Created Price Band (Low, Medium, High) |
| 6 | Handle Nulls | Replaced missing values with meaningful labels |
| 7 | Final Data Types | Ensured correct data types for reporting and relationships |
| 8 | Refresh Validation | Refreshed all queries successfully with no errors |

**Status:** Completed.

## Role of Each Table

| Table | Role |
|---|---|
| Dim_Customer | Stores customer information and attributes used to analyze customer behavior and order distribution. |
| Dim_Product | Contains product details and categories used to analyze sales and product performance. |
| Dim_Seller | Stores seller information and geographic attributes used to analyze seller performance. |
| Dim_PaymentType | Contains payment method descriptions used to analyze payment preferences. |
| Dim_Date | Provides a continuous date dimension for time-based analysis and reporting. |
| Fact_Orders | Stores order-level information, including purchase dates, delivery dates, order status, and review scores. |
| Fact_OrderItems | Stores individual order items, including product, seller, price, and freight information. |
| Fact_Payments | Stores payment transactions, including payment type, installments, and payment values. |

### Data Limitations and Time Intelligence Considerations

- The year 2016 contains only a few active months of data.
- The year 2018 ends before the end of the calendar year.
- Therefore, Year-over-Year (YoY) and Month-over-Month (MoM) calculations may produce misleading or unusual results at the beginning and end of the dataset.
- Time-based comparisons should consider the available data coverage to avoid incorrect conclusions.

## DAX Measures and Calculated Columns

### 1. DAX Measures Overview

A total of **23 DAX measures** were created and organized into logical groups to support sales, delivery, customer, review, payment, and time-based analysis.

| # | Measure | Display Folder | Format | Purpose |
|---|---|---|---|---|
| 1 | Total Revenue | Sales | Currency | Calculates total product revenue. |
| 2 | Total Freight | Sales | Currency | Calculates total freight charges. |
| 3 | Net Sales | Sales | Currency | Calculates total net sales. |
| 4 | Orders | Sales | Whole Number | Counts distinct orders. |
| 5 | Items Sold | Sales | Whole Number | Counts the total order items sold. |
| 6 | Average Order Value | Sales | Currency | Calculates average revenue per order. |
| 7 | Avg Delivery Days | Delivery | Decimal | Calculates average delivery duration. |
| 8 | Late Orders | Delivery | Whole Number | Counts orders delivered late. |
| 9 | On-Time % | Delivery | Percentage | Measures the percentage of delivered orders completed on time. |
| 10 | Late % by Category | Delivery | Percentage | Analyzes late delivery rates across product categories. |
| 11 | Delivered Orders (By Delivery Date) | Delivery | Whole Number | Counts orders using the delivered date relationship. |
| 12 | Unique Customers | Customer | Whole Number | Counts distinct customers. |
| 13 | Repeat Customer Rate | Customer | Percentage | Calculates the percentage of customers who placed multiple orders. |
| 14 | Avg Review Score | Reviews | Decimal | Calculates the average review score. |
| 15 | % 5-Star Reviews | Reviews | Percentage | Calculates the percentage of five-star reviews. |
| 16 | Total Payment Value | Payments | Currency | Calculates the total payment value. |
| 17 | Payment Mix % | Payments | Percentage | Calculates each payment type's share of total payments. |
| 18 | Revenue MoM Growth % | Time Intelligence | Percentage | Measures month-over-month revenue growth. |
| 19 | Revenue YTD | Time Intelligence | Currency | Calculates year-to-date revenue. |
| 20 | Revenue Running Total | Time Intelligence | Currency | Calculates cumulative revenue over time. |
| 21 | Seller Rank by Revenue | Ranking & Logic | Whole Number | Ranks sellers based on revenue. |
| 22 | Category % of Total Revenue | Ranking & Logic | Percentage | Calculates each category's contribution to total revenue. |
| 23 | Delivery Status Label | Ranking & Logic | Text | Classifies delivery status as On Time, Late, or Not Delivered. |

**Measure Metadata**

Each measure is assigned:
- A descriptive name.
- An appropriate data format.
- A logical Display Folder.
- An owner.
- A short description of its analytical purpose.

### 2. DAX Functions Used

The measures cover the required DAX concepts and functions:

| Function / Concept | Application |
|---|---|
| SUMX | Calculates revenue using row-level iteration. |
| AVERAGEX | Calculates average delivery days over filtered orders. |
| CALCULATE | Modifies filter context for analytical calculations. |
| DIVIDE | Performs safe division in percentage and ratio measures. |
| VAR / RETURN | Stores intermediate calculations and improves readability. |
| DISTINCTCOUNT | Counts unique orders and customers. |
| FILTER + ALL | Calculates running total independently of the current date filter. |
| ALL / ALLSELECTED | Supports ranking and percentage-of-total calculations. |
| DATEADD | Retrieves previous-month revenue for MoM growth. |
| TOTALYTD | Calculates year-to-date revenue. |
| RANKX | Ranks sellers by revenue. |
| CROSSFILTER | Temporarily changes relationship filter direction when required. |
| USERELATIONSHIP | Activates the inactive delivery-date relationship in a measure. |
| IF / SWITCH | Implements conditional classifications and labels. |

### 3. Calculated Columns

Two calculated columns were created to support row-level classification and customer segmentation.

#### 3.1 Delivery Performance Bucket

**Table:** Fact_Orders

Classifies orders based on their actual delivery date compared with the estimated delivery date.

| Condition | Result |
|---|---|
| No delivery date | Not Delivered |
| Delivered after estimated date | Late |
| Delivered at least 3 days before estimated date | Early |
| Otherwise | On Time |

#### 3.2 Customer Value Segment

**Table:** Dim_Customer

Segments customers according to their total spending.

| Customer Spend | Segment |
|---|---|
| 300 or more | High Spend |
| 100 to less than 300 | Medium Spend |
| Greater than 0 to less than 100 | Low Spend |
| 0 or no spending | No Spend |

The calculation uses CALCULATE and CROSSFILTER to evaluate customer spending across the related fact tables.

### 4. Validation and Review

The DAX implementation was reviewed to verify:

- The required number of measures was achieved (23 measures).
- Measures cover the main analytical areas.
- Required DAX functions and concepts are represented.
- Two calculated columns are implemented.
- Percentage, currency, numeric, and text formats are appropriate.
- Measures are organized into logical Display Folders.
- Measure descriptions and ownership are documented in the Measure Register.

**Status: DAX Measures and Calculated Columns Reviewed.**

## What-If Analysis – Freight Discount %

### 1. Business Question

What would happen to Net Sales and Freight Revenue if the marketplace reduced the freight charged to customers by a selected percentage?

This analysis allows management to simulate different freight discount scenarios and evaluate their financial impact.

### 2. What-If Parameter

A What-If parameter named **Freight Discount %** was created with the following configuration:

| Setting | Value |
|---|---|
| Minimum | 0% |
| Maximum | 30% |
| Increment | 5% |
| Default Value | 0% |

The parameter is available as an interactive slicer, allowing users to select the desired freight discount percentage.

### 3. Selected Discount Measure

A DAX measure uses `SELECTEDVALUE` to retrieve the selected discount percentage.

If no value is selected, the measure returns the default value of 0%.

### 4. Scenario Measures

The following measures were created to evaluate the impact of the selected discount:

| Measure | Purpose |
|---|---|
| Original Net Sales | Displays Net Sales before applying any discount. |
| Scenario Freight | Calculates freight revenue after applying the selected discount. |
| Scenario Net Sales | Calculates Net Sales after applying the freight discount. |
| Net Sales Difference | Shows the difference between original and scenario Net Sales. |
| Net Sales % Change | Shows the percentage change in Net Sales. |

### 5. Display and Interaction

The What-If analysis includes the following KPIs:

- Original Net Sales.
- Scenario Net Sales.
- Scenario Freight.
- Net Sales Difference.
- Net Sales % Change.
- Freight Discount % slicer.

Changing the slicer selection updates the scenario measures to reflect the selected discount.

### 6. Business Assumptions and Limitations

The analysis uses the following assumptions:

- Order volume remains constant regardless of the selected freight discount.
- The discount directly reduces the freight amount charged to customers.
- The analysis recalculates Net Sales and Freight Revenue based on the selected discount.
- Changes in customer demand, order frequency, and actual shipping costs are not modeled.

A manager can use this analysis to evaluate different freight subsidy levels and understand their financial impact before making pricing decisions.

However, the results represent a financial simulation rather than a complete prediction of customer behavior or business profitability.

### 7. Scenario Testing

Scenario testing is 

| Test | Freight Discount | Expected Result |
|---|---:|---|
| Scenario 1 | 0% | Scenario Freight and Scenario Net Sales match their original values. |
| Scenario 2 | 15% | Freight Revenue decreases by 15%. |
| Scenario 3 | 30% | Freight Revenue decreases by 30%. |

# DAX Explanation and Validation

## 1. Explanation of Key DAX Measures

### 1. Total Revenue

| Item | Description |
|---|---|
| Purpose | Calculates total revenue generated from sold products. |
| Calculation | Iterates through all order items and sums their prices using `SUMX`. |
| Filter Context | Changes according to Year, Category, Seller, and other applicable filters. |

```dax
Total Revenue =
SUMX(
    Fact_OrderItems,
    Fact_OrderItems[price]
)
```

### 2. Average Order Value

| Item | Description |
|---|---|
| Purpose | Calculates average revenue per order. |
| Calculation | Divides Total Revenue by the number of distinct Orders. |
| Filter Context | Recalculates according to selected dates, customers, and other applicable filters. |

```dax
Average Order Value =
DIVIDE(
    [Total Revenue],
    [Orders],
    0
)
```

### 3. On-Time %

| Item | Description |
|---|---|
| Purpose | Measures the percentage of delivered orders completed on time. |
| Calculation | Divides on-time delivered orders by all delivered orders. |
| Filter Context | Changes according to date, customer, and other filters affecting orders. |

```dax
On-Time % =
VAR DeliveredOrders =
    CALCULATE(
        [Orders],
        Fact_Orders[order_status] = "delivered"
    )
VAR OnTimeOrders =
    CALCULATE(
        [Orders],
        Fact_Orders[order_status] = "delivered",
        Fact_Orders[is_late] = FALSE()
    )
RETURN
    DIVIDE(OnTimeOrders, DeliveredOrders, 0)
```

### 4. Late % by Category

| Item | Description |
|---|---|
| Purpose | Measures the percentage of late orders associated with each product category. |
| Calculation | Calculates total and late orders while using `CROSSFILTER` to allow category filters to reach orders. |
| Filter Context | Responds to Category filters through the temporary bidirectional filter behavior. |

```dax
Late % by Category =
VAR TotalOrdersByItemDim =
    CALCULATE(
        [Orders],
        CROSSFILTER(
            Fact_Orders[order_id],
            Fact_OrderItems[order_id],
            BOTH
        )
    )
VAR LateOrdersByItemDim =
    CALCULATE(
        [Late Orders],
        CROSSFILTER(
            Fact_Orders[order_id],
            Fact_OrderItems[order_id],
            BOTH
        )
    )
RETURN
    DIVIDE(
        LateOrdersByItemDim,
        TotalOrdersByItemDim,
        0
    )
```

### 5. Repeat Customer Rate

| Item | Description |
|---|---|
| Purpose | Calculates the percentage of customers who placed multiple orders. |
| Calculation | Counts customers with more than one order and divides by the total number of unique customers. |
| Filter Context | Recalculates based on applicable customer and date filters. |

```dax
Repeat Customer Rate =
VAR CustomersWithMultipleOrders =
    COUNTROWS(
        FILTER(
            VALUES(Dim_Customer[customer_unique_id]),
            CALCULATE([Orders]) > 1
        )
    )
RETURN
    DIVIDE(
        CustomersWithMultipleOrders,
        [Unique Customers],
        0
    )
```

### 6. Payment Mix %

| Item | Description |
|---|---|
| Purpose | Calculates each payment type's contribution to total payment value. |
| Calculation | Divides the current payment value by the total payment value across selected payment types. |
| Filter Context | Respects external selections such as dates while comparing payment types. |

```dax
Payment Mix % =
VAR CurrentPayment =
    [Total Payment Value]
VAR AllPayments =
    CALCULATE(
        [Total Payment Value],
        ALLSELECTED(Dim_PaymentType)
    )
RETURN
    DIVIDE(
        CurrentPayment,
        AllPayments,
        0
    )
```

### 7. Revenue MoM Growth %

| Item | Description |
|---|---|
| Purpose | Measures month-over-month revenue growth. |
| Calculation | Compares current month revenue with previous month revenue and divides the difference by previous month revenue. |
| Filter Context | Depends on the selected date context and previous-month data. |

```dax
Revenue MoM Growth % =
VAR CurrentMonthRev =
    [Total Revenue]
VAR PrevMonthRev =
    CALCULATE(
        [Total Revenue],
        DATEADD(Dim_Date[Date], -1, MONTH)
    )
RETURN
    DIVIDE(
        CurrentMonthRev - PrevMonthRev,
        PrevMonthRev
    )
```

### 8. Seller Rank by Revenue

| Item | Description |
|---|---|
| Purpose | Ranks sellers according to generated revenue. |
| Calculation | Uses `RANKX` to rank sellers in descending order based on Total Revenue. |
| Filter Context | Removes the seller filter for comparison while retaining applicable filters such as Year. |

```dax
Seller Rank by Revenue =
IF(
    HASONEVALUE(Dim_Seller[seller_id]),
    RANKX(
        ALL(Dim_Seller),
        [Total Revenue],
        ,
        DESC,
        DENSE
    )
)
```

---

## 2. Row Context vs. Filter Context

| Concept | Explanation | Example |
|---|---|---|
| Row Context | Evaluates an expression for the current row, commonly used by iterator functions. | `SUMX(Fact_OrderItems, Fact_OrderItems[price])` |
| Filter Context | Determines which rows are included in a calculation based on slicers, visual filters, or DAX filters. | Selecting a specific year filters the related data and changes Total Revenue. |

**Row Context Example:**

`SUMX` iterates through `Fact_OrderItems`, evaluates the price of each individual row, and adds the results.

**Filter Context Example:**

When a user selects a specific year, the date filter affects the related fact data, and Total Revenue is recalculated for that year.

## 3. CALCULATE – Changing Filter Context

| Item | Description |
|---|---|
| Function | `CALCULATE` |
| Purpose | Evaluates an expression under a modified filter context. |
| Example Measure | Late Orders |

```dax
Late Orders =
CALCULATE(
    [Orders],
    Fact_Orders[is_late] = TRUE()
)
```

**Explanation:**

- `[Orders]` is the original measure.
- `CALCULATE` modifies its filter context.
- `Fact_Orders[is_late] = TRUE()` applies a filter that includes only late orders.
- The result is the number of late orders instead of all orders.

---

## 4. SQL and Python Validation

Validation is pending until the dataset is loaded and ground-truth results are provided by Ahmed Wael.

| Measure | Power BI Value | SQL Value | Python Value | Match |
|---|---|---|---|---|
| Total Revenue | Pending | Pending | Pending | Pending |
| Orders (Distinct) | Pending | Pending | Pending | Pending |
| Avg Delivery Days / On-Time % | Pending | Pending | Pending | Pending |


**Status:** DAX explanations and context examples documented. 