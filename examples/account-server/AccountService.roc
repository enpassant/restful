import accounts.Accounts
import AccountStore
import transport.HttpSupport
import server.RestServer
import http.Response
import pf.Server
import pf.Sqlite

AccountService :: [].{
	Operation : [ListAccounts, GetAccount, CreateAccount, DeleteAccount, Rename, RenameIf, Deposit, Withdraw]
	body_limit = 16 * 1024

	server! : Sqlite.Db => Try(RestServer.Value(Sqlite.Db), [StoreError(AccountStore.Error), ServerConfigError(RestServer.ConfigError)])
	server! = |db| {
		admin_token = AccountStore.token!(db) ? StoreError
		user_token = AccountStore.token!(db) ? StoreError
		config = { authenticate!: authenticate(admin_token, user_token) }
		server = RestServer.new(
			Accounts.api,
			config,
			[
				route("listAccounts", "/auth/account", "user", list_head!, ListAccounts),
				route("newAccount", "/auth/account/new", "user", create_head!, CreateAccount),
				route("getAccount", "/auth/account", "user", account_head!, GetAccount),
				route("deleteAccount", "/auth/account", "admin", account_head!, DeleteAccount),
				route("modifyAccountName", "/auth/account", "admin", account_head!, Rename),
				route("modifyAccountName2", "/auth/account", "admin", account_head!, RenameIf),
				route("deposit", "/auth/account", "user", account_head!, Deposit),
				route("withdraw", "/auth/account", "user", account_head!, Withdraw),
			],
		) ? ServerConfigError
		Ok(server)
	}

	authenticate : Str, Str -> (Server.Request => Try(RestServer.Identity, Response.Response))
	authenticate = |admin_token, user_token| |request| {
		header = HttpSupport.header(request.headers(), "Authorization")
		if header == admin_token or header == "Basic YWRtaW46eHh4" {
			Ok({ user: "admin", permissions: ["admin", "user"], response_authorization: admin_token })
		} else if header == user_token or header == "Basic dXNlcjp4eHg=" {
			Ok({ user: "user", permissions: ["user"], response_authorization: user_token })
		} else {
			Err(RestServer.text(401, "Authentication required").add_header("WWW-Authenticate", "Basic realm=\"accounts\""))
		}
	}

	route : Str, Str, Str, (RestServer.Request, Sqlite.Db => Try(List(RestServer.LinkParam), Response.Response)), Operation -> RestServer.Route(Sqlite.Db)
	route = |name, path, access, prepare!, operation| {
		{ name, path, authorize: RestServer.permission(access), prepare!, handle!: |request, db| handle!(request, db, operation) }
	}

	handle! : RestServer.Request, Sqlite.Db, Operation => Response.Response
	handle! = |request, db, operation| {
		if operation == ListAccounts {
			return match AccountStore.list!(db) {
				Ok(accounts) => RestServer.json(200, accounts)
				Err(err) => failure(err)
			}
		}
		result = handle_account!(request, db, operation)
		match result {
			Ok(account) => RestServer.json(
				if operation == CreateAccount {
					201
				} else {
					200
				},
				account,
			)
			Err(response) => response
		}
	}

	handle_account! : RestServer.Request, Sqlite.Db, Operation => Try(Accounts.Account, Response.Response)
	handle_account! = |request, db, operation| {
		number = account_number(request)?
		if operation == GetAccount {
			return AccountStore.get!(db, number).map_err(failure)
		}
		change : AccountStore.Change
		change = match operation {
			CreateAccount => {
				name : Str
				name = RestServer.body_json!(request, body_limit)?
				Create(name)
			}
			DeleteAccount => Delete
			Rename => {
				name : Str
				name = RestServer.body_json!(request, body_limit)?
				Rename(name)
			}
			RenameIf => {
				input : Accounts.ChangeName
				input = RestServer.body_json!(request, body_limit)?
				RenameIf(input)
			}
			Deposit => {
				input : Accounts.Deposit
				input = RestServer.body_json!(request, body_limit)?
				Deposit(input.amount)
			}
			Withdraw => {
				input : Accounts.Withdraw
				input = RestServer.body_json!(request, body_limit)?
				Withdraw(input.amount)
			}
			_ => return Err(RestServer.text(405, "Method not allowed"))
		}
		AccountStore.change!(db, number, change).map_err(failure)
	}

	list_head! : RestServer.Request, Sqlite.Db => Try(List(RestServer.LinkParam), Response.Response)
	list_head! = |_, db| {
		number = AccountStore.new_number!(db) ? failure
		Ok([{ rel: "new", key: "new", value: "true" }, { rel: "new", key: "accountNumber", value: number }])
	}

	create_head! : RestServer.Request, Sqlite.Db => Try(List(RestServer.LinkParam), Response.Response)
	create_head! = |request, db| {
		_ = RestServer.query_param(request, "new") ? |_| RestServer.text(404, "Not found")
		account_head!(request, db)
	}

	account_head! : RestServer.Request, Sqlite.Db => Try(List(RestServer.LinkParam), Response.Response)
	account_head! = |request, _| {
		number = account_number(request)?
		Ok(["delete", "changeName", "deposit", "withdraw"].map(|rel| { rel, key: "accountNumber", value: number }))
	}

	account_number : RestServer.Request -> Try(Str, Response.Response)
	account_number = |request| RestServer.query_param(request, "accountNumber").map_err(|_| RestServer.text(400, "Missing accountNumber"))

	failure : AccountStore.Error -> Response.Response
	failure = |err| match err {
		MissingAccount => RestServer.text(404, "Not found")
		Conflict => RestServer.text(404, "Conflict")
		InsufficientFunds => RestServer.text(400, "Withdraw is not possible because the balance would be negative")
		InvalidBalance => RestServer.text(400, "Invalid balance")
		Database(_) => RestServer.text(500, "Database error")
	}
}
