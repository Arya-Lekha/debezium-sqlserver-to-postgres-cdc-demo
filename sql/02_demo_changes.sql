-- =========================================================
-- Run these one at a time DURING the live demo, checking
-- PostgreSQL after each one to show the change arrive.
--
-- sqlcmd -S localhost -U sa -P 'Passw0rd!' -d testdb -i sql/02_demo_changes.sql
-- (or paste each statement in one at a time for a live walkthrough)
-- =========================================================

-- 1) INSERT — a brand new customer
INSERT INTO dbo.customers (id, name, email) VALUES
 (4, 'Sanad Varma', 'sanad@example.com');
GO

-- 2) UPDATE — change an existing customer's email
UPDATE dbo.customers
SET email = 'anjali.nair@example.com', updated_at = GETDATE()
WHERE id = 1;
GO

-- 3) DELETE — remove a customer
DELETE FROM dbo.customers WHERE id = 2;
GO
