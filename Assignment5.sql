USE Northwind;
GO

-- Task 1

-- 1.1
DROP TABLE IF EXISTS Project_AuditLog;
GO

CREATE TABLE Project_AuditLog
(
LogID INT IDENTITY(1,1) PRIMARY KEY,
TableName NVARCHAR(50) NOT NULL,
ActionPerformed NVARCHAR(50) NOT NULL,
ActionDate DATETIME DEFAULT GETDATE()
);
GO

-- 1.2
ALTER TABLE Project_AuditLog
ADD CONSTRAINT CK_AuditLog_Action CHECK (LEN(ActionPerformed) > 0);
GO

-- 1.3
-- CREATE TABLE: start of the object's life
-- ALTER TABLE: changes the structure while the table is in use
-- DROP TABLE: end of life, removes the table and its data


-- Task 2

-- 2.1
SELECT UPPER(ProductName) AS ProductName,
CASE WHEN UnitPrice > 50 THEN 'Premium' ELSE 'Standard' END AS PriceCategory
FROM Products;

-- 2.2
SELECT ProductID,
ProductName,
CAST(UnitPrice AS DECIMAL(10,2)) AS UnitPrice,
UnitsInStock
FROM Products
WHERE Discontinued = 0 AND UnitsInStock > 0
ORDER BY Products.UnitPrice DESC;

-- 2.3
SELECT CustomerID,
CompanyName,
COALESCE(Region, 'No Region') AS Region,
CASE WHEN Region IS NULL THEN 'Missing' ELSE 'Real Value' END AS RegionStatus
FROM Customers;
GO


-- Task 3

-- 3.1
SELECT City, Country FROM Customers
UNION
SELECT City, Country FROM Employees;

-- 3.2
SELECT c.CategoryName, COUNT(p.ProductID) AS ProductCount
FROM Categories c
INNER JOIN Products p ON c.CategoryID = p.CategoryID
GROUP BY c.CategoryName
HAVING COUNT(p.ProductID) > 10;

-- 3.3
SELECT e.FirstName + ' ' + e.LastName AS EmployeeName,
ISNULL(m.FirstName + ' ' + m.LastName, 'No Manager') AS ManagerName
FROM Employees e
LEFT JOIN Employees m ON e.ReportsTo = m.EmployeeID;

-- 3.4
SELECT City FROM Customers
INTERSECT
SELECT City FROM Employees;
GO


-- Task 4

-- 4.1
WITH EmpSales AS
(
SELECT o.EmployeeID, SUM(od.Quantity * od.UnitPrice) AS TotalSales
FROM Orders o
INNER JOIN [Order Details] od ON o.OrderID = od.OrderID
GROUP BY o.EmployeeID
)
SELECT e.FirstName, s.TotalSales
FROM EmpSales s
INNER JOIN Employees e ON s.EmployeeID = e.EmployeeID
ORDER BY s.TotalSales DESC;

-- 4.2
SELECT c.CustomerID
FROM Customers c
WHERE NOT EXISTS (SELECT 1 FROM Orders o WHERE o.CustomerID = c.CustomerID);

-- 4.3
SELECT p.ProductName, p.CategoryID, p.UnitPrice
FROM Products p
WHERE p.UnitPrice > (SELECT AVG(p2.UnitPrice)
FROM Products p2
WHERE p2.CategoryID = p.CategoryID);

-- 4.4
DROP TABLE IF EXISTS #TopProducts;

SELECT ProductID, ProductName, UnitPrice
INTO #TopProducts
FROM Products
WHERE UnitPrice > 50;

SELECT * FROM #TopProducts ORDER BY UnitPrice DESC;

-- 4.5
DECLARE @TopCategories TABLE
(
CategoryID INT,
CategoryName NVARCHAR(15),
ProductCount INT
);

INSERT INTO @TopCategories (CategoryID, CategoryName, ProductCount)
SELECT TOP 3 c.CategoryID, c.CategoryName, COUNT(*)
FROM Categories c
INNER JOIN Products p ON c.CategoryID = p.CategoryID
GROUP BY c.CategoryID, c.CategoryName
ORDER BY COUNT(*) DESC;

SELECT * FROM @TopCategories;
GO

-- 4.6
-- #Temp is visible only to the session that created it, ##Temp is visible to all sessions
-- on a shared server another student can read, change or drop it, or use the same name


-- Task 5

-- 5.1
GO
CREATE OR ALTER VIEW vw_CustomerOrderSummary
AS
SELECT c.CustomerID, c.CompanyName, COUNT(o.OrderID) AS NumberOfOrders
FROM Customers c
LEFT JOIN Orders o ON c.CustomerID = o.CustomerID
GROUP BY c.CustomerID, c.CompanyName;
GO

SELECT * FROM vw_CustomerOrderSummary;
GO

-- 5.2
CREATE OR ALTER PROCEDURE sp_GetCustomerOrders
@CustomerID NCHAR(5)
AS
BEGIN
SELECT * FROM Orders WHERE CustomerID = @CustomerID;
END;
GO

EXEC sp_GetCustomerOrders @CustomerID = 'ALFKI';
GO

-- 5.3
CREATE OR ALTER FUNCTION fn_GetCustomerOrderCount (@CustomerID NCHAR(5))
RETURNS INT
AS
BEGIN
DECLARE @Total INT;
SELECT @Total = COUNT(*) FROM Orders WHERE CustomerID = @CustomerID;
RETURN @Total;
END;
GO

SELECT dbo.fn_GetCustomerOrderCount('ALFKI') AS OrderCount;
GO

-- 5.4
-- normal view saves only the query, indexed view saves the result on disk
-- useful for heavy summaries that are read a lot because the result is already calculated
-- the saved data has to stay up to date, and that adds cost on insert, update and delete


-- Task 6

-- 6.1, 6.2, 6.3
SELECT ProductID, UnitPrice FROM Products WHERE ProductID = 1;

BEGIN TRY
BEGIN TRANSACTION;
SAVE TRANSACTION BeforePriceUpdate;
UPDATE Products
SET UnitPrice = UnitPrice + 5
WHERE ProductID = 1;
SELECT 1/0;
COMMIT TRANSACTION;
END TRY
BEGIN CATCH
IF XACT_STATE() = 1
ROLLBACK TRANSACTION BeforePriceUpdate;
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
SELECT ERROR_MESSAGE() AS ErrorMessage;
END CATCH;

SELECT ProductID, UnitPrice FROM Products WHERE ProductID = 1;
GO

-- 6.4
-- ACID: Atomicity (all or nothing), Consistency (data stays valid),
-- Isolation (transactions don't affect each other), Durability (committed data is not lost)
-- Blocking: a session waits for a lock held by another session
-- Deadlock: two sessions wait for each other, SQL Server kills one of them


-- Task 7

-- 7.1
GO
CREATE OR ALTER TRIGGER trg_AuditProducts
ON Products
AFTER UPDATE
AS
BEGIN
SET NOCOUNT ON;
INSERT INTO Project_AuditLog (TableName, ActionPerformed)
SELECT 'Products', 'Product Updated'
FROM inserted;
END;
GO

-- 7.2
CREATE OR ALTER TRIGGER trg_AuditProductsDelete
ON Products
AFTER DELETE
AS
BEGIN
SET NOCOUNT ON;
INSERT INTO Project_AuditLog (TableName, ActionPerformed)
SELECT 'Products', 'Product Deleted'
FROM deleted;
END;
GO

UPDATE Products SET UnitPrice = UnitPrice WHERE ProductID IN (1, 2);

INSERT INTO Products (ProductName, UnitPrice) VALUES ('Test Product', 10);
DELETE FROM Products WHERE ProductID = SCOPE_IDENTITY();

SELECT * FROM Project_AuditLog;
GO

-- 7.3
-- the trigger runs inside the same transaction, so a big trigger makes it slower and holds locks longer
-- it runs automatically, so slow queries and bugs in it are hard to notice
-- it fires once per statement, so inserted and deleted can have many rows

-- 7.4
-- useful on a view that joins more than one table, to send the insert or update to the right base tables


-- Task 8

-- 8.1
DROP TABLE IF EXISTS #Staging_Shippers;

CREATE TABLE #Staging_Shippers
(
ShipperID INT,
CompanyName NVARCHAR(50)
);

INSERT INTO #Staging_Shippers (ShipperID, CompanyName)
VALUES (1, 'Speedy Express V2'),
(4, 'Global Logistics');

-- 8.2
SET IDENTITY_INSERT Shippers ON;

MERGE Shippers AS t
USING #Staging_Shippers AS s
ON t.ShipperID = s.ShipperID
WHEN MATCHED THEN
UPDATE SET t.CompanyName = s.CompanyName
WHEN NOT MATCHED BY TARGET THEN
INSERT (ShipperID, CompanyName)
VALUES (s.ShipperID, s.CompanyName);

SET IDENTITY_INSERT Shippers OFF;

SELECT * FROM Shippers;

-- 8.3
DECLARE @Watermark DATETIME = '19980401';

SELECT OrderID, CustomerID, OrderDate
FROM Orders
WHERE OrderDate > @Watermark
ORDER BY OrderDate;

SELECT @Watermark = MAX(OrderDate) FROM Orders WHERE OrderDate > @Watermark;

SELECT @Watermark AS NextWatermark;

-- 8.4
SELECT t.ShipperID, t.CompanyName
FROM Shippers t
LEFT JOIN #Staging_Shippers s ON t.ShipperID = s.ShipperID
WHERE s.ShipperID IS NULL;
GO

-- Soft Delete: the row stays but is marked as deleted, like IsDeleted = 1
-- Hard Delete: the row is removed from the table
-- a row can be missing only because the source load was not complete, so deleting has to be a clear decision

-- 8.5
-- the MERGE matches on ShipperID, so the second run updates the same rows and does not insert them again


-- Task 9

-- 9.1
SELECT CategoryID,
ProductName,
UnitPrice,
RANK() OVER (PARTITION BY CategoryID ORDER BY UnitPrice DESC) AS PriceRank,
DENSE_RANK() OVER (PARTITION BY CategoryID ORDER BY UnitPrice DESC) AS PriceDenseRank
FROM Products;

-- 9.2
SELECT OrderID,
CustomerID,
OrderDate,
LAG(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PreviousOrderDate
FROM Orders;

-- 9.3
WITH LatestOrders AS
(
SELECT OrderID,
CustomerID,
OrderDate,
ROW_NUMBER() OVER (PARTITION BY CustomerID ORDER BY OrderDate DESC, OrderID DESC) AS rn
FROM Orders
)
SELECT OrderID, CustomerID, OrderDate
FROM LatestOrders
WHERE rn = 1;

-- 9.4
SELECT ProductName,
UnitPrice,
NTILE(4) OVER (ORDER BY UnitPrice DESC) AS PriceQuartile
FROM Products;

-- 9.5
SELECT OrderID,
OrderDate,
Freight,
SUM(Freight) OVER (ORDER BY OrderDate, OrderID
ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS RunningFreight
FROM Orders
ORDER BY OrderDate, OrderID;
GO


-- Task 10

-- 10.1
DROP INDEX IF EXISTS IX_Orders_CustomerID ON Orders;

CREATE NONCLUSTERED INDEX IX_Orders_CustomerID
ON Orders (CustomerID)
INCLUDE (OrderDate, Freight);
GO

-- 10.2
SELECT OrderID FROM Orders WHERE YEAR(OrderDate) = 1997;

SELECT OrderID
FROM Orders
WHERE OrderDate >= '19970101' AND OrderDate < '19980101';
GO

-- 10.3
-- first query: Index Scan, because YEAR() has to run on every row
-- second query: Index Seek on the OrderDate index, reads only the 1997 range
-- Lookup: none in both, OrderID is the clustered key so it is already in the index

-- 10.4
UPDATE STATISTICS Orders;
GO
-- the optimizer uses statistics to estimate the number of rows and choose the plan
-- old statistics give wrong estimates and a bad plan

-- 10.5
-- B-Tree: the tree structure of the index, from root to leaf pages
-- Selectivity: how much a condition narrows the rows, high selectivity returns few rows
-- Clustered Index: stores the table rows ordered by the key, only one per table
-- Non-Clustered Index: separate structure with the key and a pointer to the row
-- Composite Index: index on more than one column, the order of columns matters

-- 10.6
-- OrderDate is a suitable partition column, for example a partition for each month or year
-- a query that filters by date reads only the needed partitions and skips the rest
