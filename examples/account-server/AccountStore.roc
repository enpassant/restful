import accounts.Accounts
import pf.Path
import pf.Sqlite

AccountStore :: [].{
	Error : [Database(Sqlite.QueryError), MissingAccount, Conflict, InsufficientFunds, InvalidBalance]
	Change : [Create(Str), Rename(Str), RenameIf(Accounts.ChangeName), Deposit(F64), Withdraw(F64), Delete]

	open! : Str => Try(Sqlite.Db, Error)
	open! = |filename| {
		db = Sqlite.open!(Sqlite.default_config(Path.utf8(filename))) ? Database
		_ = Sqlite.execute!({
			db,
			query: "CREATE TABLE IF NOT EXISTS accounts (accountNumber TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL, balance REAL NOT NULL)",
			params: {},
		}) ? Database
		Ok(db)
	}

	list! : Sqlite.Db => Try(List(Accounts.Account), Error)
	list! = |db| {
		rows : List(Accounts.Account)
		rows = Sqlite.query_many!({ db, query: "SELECT accountNumber, name, balance FROM accounts ORDER BY accountNumber", params: {}, limits: Sqlite.default_query_limits }) ? Database
		Ok(rows)
	}

	get! : Sqlite.Db, Str => Try(Accounts.Account, Error)
	get! = |db, accountNumber| {
		rows : List(Accounts.Account)
		rows = Sqlite.query_many!({ db, query: select_account, params: { accountNumber }, limits: Sqlite.default_query_limits }) ? Database
		first(rows)
	}

	new_number! : Sqlite.Db => Try(Str, Error)
	new_number! = |db| {
		row : { number : Str }
		row = Sqlite.query!({
			db,
			query: "SELECT printf('%012d%012d', abs(random() % 1000000000000), abs(random() % 1000000000000)) AS number",
			params: {},
			limits: Sqlite.default_query_limits,
		}) ? Database
		Ok(row.number)
	}

	token! : Sqlite.Db => Try(Str, Error)
	token! = |db| {
		row : { token : Str }
		row = Sqlite.query!({ db, query: "SELECT lower(hex(randomblob(32))) AS token", params: {}, limits: Sqlite.default_query_limits }) ? Database
		Ok("Bearer ${row.token}")
	}

	change! : Sqlite.Db, Str, Change => Try(Accounts.Account, Error)
	change! = |db, accountNumber, operation| {
		txn = Sqlite.begin!(db, Immediate) ? Database
		result = change_in!(txn, accountNumber, operation)
		match result {
			Ok(account) => {
				_ = txn.commit!() ? Database
				Ok(account)
			}
			Err(err) => {
				_ = txn.rollback!() ? Database
				Err(err)
			}
		}
	}

	select_account = "SELECT accountNumber, name, balance FROM accounts WHERE accountNumber = :accountNumber"

	first : List(Accounts.Account) -> Try(Accounts.Account, Error)
	first = |rows| rows.get(0).map_err(|_| MissingAccount)

	change_in! : Sqlite.Transaction, Str, Change => Try(Accounts.Account, Error)
	change_in! = |txn, accountNumber, operation| {
		rows : List(Accounts.Account)
		rows = txn.query_many!({ query: select_account, params: { accountNumber }, limits: Sqlite.default_query_limits }) ? Database
		match operation {
			Create(name) => return create_in!(txn, rows, accountNumber, name)
			_ => {}
		}
		account = first(rows)?
		match operation {
			Delete => {
				_ = txn.execute!({ query: "DELETE FROM accounts WHERE accountNumber = :accountNumber", params: { accountNumber } }) ? Database
				return Ok(account)
			}
			_ => {}
		}
		updated = apply_change(account, operation)?
		_ = txn.execute!({ query: "UPDATE accounts SET name = :name, balance = :balance WHERE accountNumber = :accountNumber", params: updated }) ? Database
		Ok(updated)
	}

	create_in! : Sqlite.Transaction, List(Accounts.Account), Str, Str => Try(Accounts.Account, Error)
	create_in! = |txn, rows, accountNumber, name| {
		match first(rows) {
			Ok(account) => if account.name == name {
				Ok(account)
			} else {
				Err(Conflict)
			}
			Err(_) => {
				account : Accounts.Account
				account = { accountNumber, name, balance: 0 }
				_ = txn.execute!({ query: "INSERT INTO accounts (accountNumber, name, balance) VALUES (:accountNumber, :name, :balance)", params: account }) ? Database
				Ok(account)
			}
		}
	}

	apply_change : Accounts.Account, Change -> Try(Accounts.Account, Error)
	apply_change = |account, operation| {
		updated = match operation {
			Rename(name) => { ..account, name }
			RenameIf({ currentName, newName }) => if currentName == account.name {
				{ ..account, name: newName }
			} else {
				return Err(MissingAccount)
			}
			Deposit(amount) => { ..account, balance: account.balance + amount }
			Withdraw(amount) => {
				balance = account.balance - amount
				if balance < 0 {
					return Err(InsufficientFunds)
				}
				{ ..account, balance }
			}
			_ => account
		}
		# NaN and infinities cannot round-trip as JSON balances.
		if updated.balance - updated.balance != 0 {
			Err(InvalidBalance)
		} else {
			Ok(updated)
		}
	}
}
