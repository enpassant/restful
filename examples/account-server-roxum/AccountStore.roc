import accounts.Accounts
import pg.Postgres
import pf.Random

AccountStore :: [].{
	Error : [Database, MissingAccount, Conflict, InsufficientFunds, InvalidBalance]
	Change : [Create(Str), Rename(Str), RenameIf(Accounts.ChangeName), Deposit(F64), Withdraw(F64), Delete]
	Row : { account_number : Str, name : Str, balance : F64 }

	initialize! : Postgres.Pool => Try({}, Error)
	initialize! = |db| {
		_ = Postgres.execute!(db, "CREATE TABLE IF NOT EXISTS accounts (account_number text PRIMARY KEY, name text NOT NULL, balance double precision NOT NULL)", []) ? |_| Database
		Ok({})
	}

	list! : Postgres.Pool => Try(List(Accounts.Account), Error)
	list! = |db| {
		rows : List(Row)
		rows = Postgres.query!(db, "SELECT account_number, name, balance FROM accounts ORDER BY account_number", []) ? |_| Database
		Ok(rows.map(account))
	}

	get! : Postgres.Pool, Str => Try(Accounts.Account, Error)
	get! = |db, number| {
		rows : List(Row)
		rows = Postgres.query!(db, "SELECT account_number, name, balance FROM accounts WHERE account_number = $1", [Postgres.Param.Text(number)]) ? |_| Database
		first(rows, MissingAccount)
	}

	new_number! : {} => Str
	new_number! = |{}| {
		first_part = (1_000_000_000_000 + Random.u64!({}) % 1_000_000_000_000).to_str().drop_prefix("1")
		second_part = (1_000_000_000_000 + Random.u64!({}) % 1_000_000_000_000).to_str().drop_prefix("1")
		"${first_part}${second_part}"
	}

	change! : Postgres.Pool, Str, Change => Try(Accounts.Account, Error)
	change! = |db, number, change| {
		key = Postgres.Param.Text(number)
		match change {
			Create(name) => {
				rows : List(Row)
				rows = Postgres.query!(
					db,
					"INSERT INTO accounts AS existing (account_number, name, balance) VALUES ($1, $2, 0) ON CONFLICT (account_number) DO UPDATE SET name = EXCLUDED.name WHERE existing.name = EXCLUDED.name RETURNING account_number, name, balance",
					[key, Postgres.Param.Text(name)],
				) ? |_| Database
				first(rows, Conflict)
			}
			Delete => {
				rows : List(Row)
				rows = Postgres.query!(db, "DELETE FROM accounts WHERE account_number = $1 RETURNING account_number, name, balance", [key]) ? |_| Database
				first(rows, MissingAccount)
			}
			_ => {
				outcome = Postgres.transaction!(db, |tx| {
					# Keep the row locked through validation, update and commit.
					rows : List(Row)
					rows = Postgres.query!(tx, "SELECT account_number, name, balance FROM accounts WHERE account_number = $1 FOR UPDATE", [key])?
					current = first(rows, MissingAccount) ? AccountError
					updated = apply_change(current, change) ? AccountError
					_ = Postgres.execute!(tx, "UPDATE accounts SET name = $2, balance = $3 WHERE account_number = $1", [key, Postgres.Param.Text(updated.name), Postgres.Param.Float(updated.balance)])?
					Ok(updated)
				})
				match outcome {
					Ok(updated) => Ok(updated)
					Err(AccountError(problem)) => Err(problem)
					Err(_) => Err(Database)
				}
			}
		}
	}

	account : Row -> Accounts.Account
	account = |row| { accountNumber: row.account_number, name: row.name, balance: row.balance }

	first : List(Row), Error -> Try(Accounts.Account, Error)
	first = |rows, missing| match rows.get(0) {
		Ok(row) => Ok(account(row))
		Err(_) => Err(missing)
	}

	apply_change : Accounts.Account, Change -> Try(Accounts.Account, Error)
	apply_change = |current, change| {
		updated = match change {
			Rename(name) => { ..current, name }
			RenameIf({ currentName, newName }) => if currentName == current.name {
				{ ..current, name: newName }
			} else {
				return Err(MissingAccount)
			}
			Deposit(amount) => { ..current, balance: current.balance + amount }
			Withdraw(amount) => {
				balance = current.balance - amount
				if balance < 0 {
					return Err(InsufficientFunds)
				}
				{ ..current, balance }
			}
			_ => current
		}
		if updated.balance - updated.balance != 0 {
			Err(InvalidBalance)
		} else {
			Ok(updated)
		}
	}
}
