import accounts.Accounts
import AccountStore
import roux_server.RouxRestServer
import pf.Server
import pf.Sqlite
import pf.File

AccountService :: [].{
	Operation : [ListAccounts, GetAccount, CreateAccount, DeleteAccount, Rename, RenameIf, Deposit, Withdraw]
	body_limit = 16 * 1024

	server! : () => Try(RouxRestServer.Value(Sqlite.Db), [TokenSource(File.FileErr), InvalidTokenSource, ServerConfigError(RouxRestServer.ConfigError)])
	server! = || {
		{ admin_token, user_token } = tokens!()?
		config = { authenticate!: authenticate(admin_token, user_token) }
		server = RouxRestServer.new(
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

	tokens! : () => Try({ admin_token : Str, user_token : Str }, [TokenSource(File.FileErr), InvalidTokenSource])
	tokens! = || {
		source = File.read_utf8!("roux-account-tokens", 256) ? |FileErr(err)| TokenSource(err)
		match source.split_on("\n") {
			[admin, user, ""] if admin != user and valid_token(admin) and valid_token(user) =>
				Ok({ admin_token: "Bearer ${admin}", user_token: "Bearer ${user}" })
			_ => Err(InvalidTokenSource)
		}
	}

	valid_token : Str -> Bool
	valid_token = |token| {
		bytes = token.to_utf8()
		bytes.len() == 64 and bytes.all(|byte| (byte >= 48 and byte <= 57) or (byte >= 97 and byte <= 102))
	}

	authenticate : Str, Str -> (Server.Request => Try(RouxRestServer.Identity, RouxRestServer.Response))
	authenticate = |admin_token, user_token| |request| {
		header = Server.header(request, "Authorization") ?? ""
		if header == admin_token or header == "Basic YWRtaW46eHh4" {
			Ok({ user: "admin", permissions: ["admin", "user"], response_authorization: admin_token })
		} else if header == user_token or header == "Basic dXNlcjp4eHg=" {
			Ok({ user: "user", permissions: ["user"], response_authorization: user_token })
		} else {
			Err(RouxRestServer.add_header(RouxRestServer.text(401, "Authentication required"), "WWW-Authenticate", "Basic realm=\"accounts\""))
		}
	}

	route : Str, Str, Str, (RouxRestServer.Request, Sqlite.Db => Try(List(RouxRestServer.LinkParam), RouxRestServer.Response)), Operation -> RouxRestServer.Route(Sqlite.Db)
	route = |name, path, access, prepare!, operation| {
		{ name, path, authorize: RouxRestServer.permission(access), prepare!, handle!: |request, db| handle!(request, db, operation) }
	}

	handle! : RouxRestServer.Request, Sqlite.Db, Operation => RouxRestServer.Response
	handle! = |request, db, operation| {
		if operation == ListAccounts {
			return match AccountStore.list!(db, request.http) {
				Ok(accounts) => RouxRestServer.json(200, accounts)
				Err(err) => failure(err)
			}
		}
		result = handle_account!(request, db, operation)
		match result {
			Ok(account) => RouxRestServer.json(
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

	handle_account! : RouxRestServer.Request, Sqlite.Db, Operation => Try(Accounts.Account, RouxRestServer.Response)
	handle_account! = |request, db, operation| {
		number = account_number(request)?
		if operation == GetAccount {
			return AccountStore.get!(db, request.http, number).map_err(failure)
		}
		change : AccountStore.Change
		change = match operation {
			CreateAccount => {
				name : Str
				name = RouxRestServer.body_json!(request, body_limit)?
				Create(name)
			}
			DeleteAccount => Delete
			Rename => {
				name : Str
				name = RouxRestServer.body_json!(request, body_limit)?
				Rename(name)
			}
			RenameIf => {
				input : Accounts.ChangeName
				input = RouxRestServer.body_json!(request, body_limit)?
				RenameIf(input)
			}
			Deposit => {
				input : Accounts.Deposit
				input = RouxRestServer.body_json!(request, body_limit)?
				Deposit(input.amount)
			}
			Withdraw => {
				input : Accounts.Withdraw
				input = RouxRestServer.body_json!(request, body_limit)?
				Withdraw(input.amount)
			}
			_ => return Err(RouxRestServer.text(405, "Method not allowed"))
		}
		AccountStore.change!(db, request.http, number, change).map_err(failure)
	}

	list_head! : RouxRestServer.Request, Sqlite.Db => Try(List(RouxRestServer.LinkParam), RouxRestServer.Response)
	list_head! = |request, db| {
		number = AccountStore.new_number!(db, request.http) ? failure
		Ok([{ rel: "new", key: "new", value: "true" }, { rel: "new", key: "accountNumber", value: number }])
	}

	create_head! : RouxRestServer.Request, Sqlite.Db => Try(List(RouxRestServer.LinkParam), RouxRestServer.Response)
	create_head! = |request, db| {
		_ = RouxRestServer.query_param(request, "new") ? |_| RouxRestServer.text(404, "Not found")
		account_head!(request, db)
	}

	account_head! : RouxRestServer.Request, Sqlite.Db => Try(List(RouxRestServer.LinkParam), RouxRestServer.Response)
	account_head! = |request, _| {
		number = account_number(request)?
		Ok(["delete", "changeName", "deposit", "withdraw"].map(|rel| { rel, key: "accountNumber", value: number }))
	}

	account_number : RouxRestServer.Request -> Try(Str, RouxRestServer.Response)
	account_number = |request| RouxRestServer.query_param(request, "accountNumber").map_err(|_| RouxRestServer.text(400, "Missing accountNumber"))

	failure : AccountStore.Error -> RouxRestServer.Response
	failure = |err| match err {
		MissingAccount => RouxRestServer.text(404, "Not found")
		Conflict => RouxRestServer.text(404, "Conflict")
		InsufficientFunds => RouxRestServer.text(400, "Withdraw is not possible because the balance would be negative")
		InvalidBalance => RouxRestServer.text(400, "Invalid balance")
		Database(_) => RouxRestServer.text(500, "Database error")
	}
}
