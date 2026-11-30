import accounts.Accounts
import db/AccountQueries
import db/Database
import pf.Server
import pf.Sqlite

AccountStore :: [].{
	Error : [Database(Sqlite.Err), MissingAccount, Conflict, InsufficientFunds, InvalidBalance]
	Change : [Create(Str), Rename(Str), RenameIf(Accounts.ChangeName), Deposit(F64), Withdraw(F64), Delete]

	open! : Str => Try(Sqlite.Db, Error)
	open! = |filename| Sqlite.open!(Database.at(filename), { synchronous: Full }).map_err(db_error)

	list! : Sqlite.Db, Server.Request => Try(List(Accounts.Account), Error)
	list! = |db, request| {
		rows = AccountQueries.list_accounts!(Sqlite.read(db, request)) ? db_error
		Ok(rows.map(|row| { accountNumber: row.account_number, name: row.name, balance: row.balance }))
	}

	get! : Sqlite.Db, Server.Request, Str => Try(Accounts.Account, Error)
	get! = |db, request, number| find!(Sqlite.read(db, request), number)

	new_number! : Sqlite.Db, Server.Request => Try(Str, Error)
	new_number! = |db, request| {
		row = AccountQueries.new_number!(Sqlite.read(db, request)) ? lookup_error
		Ok(row.number)
	}

	token! : Sqlite.Db, Server.Request => Try(Str, Error)
	token! = |db, request| {
		row = AccountQueries.token!(Sqlite.read(db, request)) ? lookup_error
		Ok("Bearer ${row.token}")
	}

	# Read the HTTP body before entering this function. Roux rolls back an
	# uncommitted write when the request returns an error response.
	change! : Sqlite.Db, Server.Request, Str, Change => Try(Accounts.Account, Error)
	change! = |db, request, number, operation| {
		tx = Sqlite.write!(db, request) ? db_error
		account = change_in!(tx, number, operation)?
		_ = Sqlite.commit!(tx) ? db_error
		Ok(account)
	}

	find! : Sqlite.Read, Str => Try(Accounts.Account, Error)
	find! = |reader, number| {
		row = AccountQueries.by_number!(reader, { account_number: number }) ? lookup_error
		Ok({ accountNumber: row.account_number, name: row.name, balance: row.balance })
	}

	change_in! : Sqlite.Write, Str, Change => Try(Accounts.Account, Error)
	change_in! = |tx, number, operation| {
		current = find!(Sqlite.reading(tx), number)
		match operation {
			Create(name) => match current {
				Ok(account) => if account.name == name {
					Ok(account)
				} else {
					Err(Conflict)
				}
				Err(MissingAccount) => {
					_ = AccountQueries.insert_account!(tx, { account_number: number, name, balance: 0 }) ? db_error
					Ok({ accountNumber: number, name, balance: 0 })
				}
				Err(err) => Err(err)
			}
			Delete => {
				account = current?
				_ = AccountQueries.delete_account!(tx, { account_number: number }) ? db_error
				Ok(account)
			}
			_ => {
				updated = apply_change(current?, operation)?
				_ = AccountQueries.update_account!(
					tx,
					{
						account_number: number,
						name: updated.name,
						balance: updated.balance,
					},
				) ? db_error
				Ok(updated)
			}
		}
	}

	db_error : [DbErr(Sqlite.Err)] -> Error
	db_error = |DbErr(err)| Database(err)

	lookup_error : [NotFound, DbErr(Sqlite.Err)] -> Error
	lookup_error = |err| match err {
		NotFound => MissingAccount
		DbErr(detail) => Database(detail)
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
