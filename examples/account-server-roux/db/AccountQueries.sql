-- name: list_accounts :many(10000)
SELECT accountNumber AS account_number, name, balance FROM accounts ORDER BY accountNumber;

-- name: by_number :one
-- @param account_number : Str
SELECT accountNumber AS account_number, name, balance FROM accounts WHERE accountNumber = :account_number;

-- name: new_number :one
-- @column number : Str
SELECT printf('%012d%012d', abs(random() % 1000000000000), abs(random() % 1000000000000)) AS number;

-- name: token :one
-- @column token : Str
SELECT lower(hex(randomblob(32))) AS token;

-- name: insert_account :exec
-- @param account_number : Str
-- @param name : Str
-- @param balance : F64
INSERT INTO accounts (accountNumber, name, balance) VALUES (:account_number, :name, :balance);

-- name: update_account :exec
-- @param account_number : Str
-- @param name : Str
-- @param balance : F64
UPDATE accounts SET name = :name, balance = :balance WHERE accountNumber = :account_number;

-- name: delete_account :exec
-- @param account_number : Str
DELETE FROM accounts WHERE accountNumber = :account_number;
