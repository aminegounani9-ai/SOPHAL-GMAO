-- Old warehouse-user grants are retained in private backup and legacy table only.
-- New IAM user-to-warehouse assignments start empty and require explicit Owner configuration.
delete from public.iam_warehouse_access;
