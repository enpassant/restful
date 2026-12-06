import accounts.Accounts
import AccountStore
import roxum_server.RoxumRestServer
import pg.Postgres
import pf.Request as HttpRequest
import pf.Random

AccountService :: [].{
	Operation : [ListAccounts, GetAccount, CreateAccount, DeleteAccount, Rename, RenameIf, Deposit, Withdraw]
	body_limit = 16 * 1024

	server! : () => Try(RoxumRestServer.Value(Postgres.Pool), [ServerConfigError(RoxumRestServer.ConfigError)])
	server! = || {
		config = { authenticate!: authenticate(token!({}), token!({})) }
		server = RoxumRestServer.new(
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

	token! : {} => Str
	token! = |{}| {
		first = Random.u64!({}).to_str()
		second = Random.u64!({}).to_str()
		"Bearer ${first}.${second}"
	}

	authenticate : Str, Str -> (HttpRequest => Try(RoxumRestServer.Identity, RoxumRestServer.Response))
	authenticate = |admin_token, user_token| |request| {
		header = RoxumRestServer.header(request, "Authorization")
		if header == admin_token or header == "Basic YWRtaW46eHh4" {
			Ok({ user: "admin", permissions: ["admin", "user"], response_authorization: admin_token })
		} else if header == user_token or header == "Basic dXNlcjp4eHg=" {
			Ok({ user: "user", permissions: ["user"], response_authorization: user_token })
		} else {
			Err(RoxumRestServer.add_header(RoxumRestServer.text(401, "Authentication required"), "WWW-Authenticate", "Basic realm=\"accounts\""))
		}
	}

	route : Str, Str, Str, (RoxumRestServer.Request, Postgres.Pool => Try(List(RoxumRestServer.LinkParam), RoxumRestServer.Response)), Operation -> RoxumRestServer.Route(Postgres.Pool)
	route = |name, path, access, prepare!, operation| {
		{ name, path, authorize: RoxumRestServer.permission(access), prepare!, handle!: |request, db| handle!(request, db, operation) }
	}

	handle! : RoxumRestServer.Request, Postgres.Pool, Operation => RoxumRestServer.Response
	handle! = |request, db, operation| {
		if operation == ListAccounts {
			return match AccountStore.list!(db) {
				Ok(accounts) => RoxumRestServer.json(200, accounts)
				Err(err) => failure(err)
			}
		}
		result = handle_account!(request, db, operation)
		match result {
			Ok(account) => RoxumRestServer.json(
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

	handle_account! : RoxumRestServer.Request, Postgres.Pool, Operation => Try(Accounts.Account, RoxumRestServer.Response)
	handle_account! = |request, db, operation| {
		number = account_number(request)?
		if operation == GetAccount {
			return AccountStore.get!(db, number).map_err(failure)
		}
		change : AccountStore.Change
		change = match operation {
			CreateAccount => {
				name : Str
				name = RoxumRestServer.body_json!(request, body_limit)?
				Create(name)
			}
			DeleteAccount => Delete
			Rename => {
				name : Str
				name = RoxumRestServer.body_json!(request, body_limit)?
				Rename(name)
			}
			RenameIf => {
				input : Accounts.ChangeName
				input = RoxumRestServer.body_json!(request, body_limit)?
				RenameIf(input)
			}
			Deposit => {
				input : Accounts.Deposit
				input = RoxumRestServer.body_json!(request, body_limit)?
				Deposit(input.amount)
			}
			Withdraw => {
				input : Accounts.Withdraw
				input = RoxumRestServer.body_json!(request, body_limit)?
				Withdraw(input.amount)
			}
			_ => return Err(RoxumRestServer.text(405, "Method not allowed"))
		}
		AccountStore.change!(db, number, change).map_err(failure)
	}

	list_head! : RoxumRestServer.Request, Postgres.Pool => Try(List(RoxumRestServer.LinkParam), RoxumRestServer.Response)
	list_head! = |_, _| {
		number = AccountStore.new_number!({})
		Ok([{ rel: "new", key: "new", value: "true" }, { rel: "new", key: "accountNumber", value: number }])
	}

	create_head! : RoxumRestServer.Request, Postgres.Pool => Try(List(RoxumRestServer.LinkParam), RoxumRestServer.Response)
	create_head! = |request, db| {
		_ = RoxumRestServer.query_param(request, "new") ? |_| RoxumRestServer.text(404, "Not found")
		account_head!(request, db)
	}

	account_head! : RoxumRestServer.Request, Postgres.Pool => Try(List(RoxumRestServer.LinkParam), RoxumRestServer.Response)
	account_head! = |request, _| {
		number = account_number(request)?
		Ok(["delete", "changeName", "deposit", "withdraw"].map(|rel| { rel, key: "accountNumber", value: number }))
	}

	account_number : RoxumRestServer.Request -> Try(Str, RoxumRestServer.Response)
	account_number = |request| RoxumRestServer.query_param(request, "accountNumber").map_err(|_| RoxumRestServer.text(400, "Missing accountNumber"))

	failure : AccountStore.Error -> RoxumRestServer.Response
	failure = |err| match err {
		MissingAccount => RoxumRestServer.text(404, "Not found")
		Conflict => RoxumRestServer.text(404, "Conflict")
		InsufficientFunds => RoxumRestServer.text(400, "Withdraw is not possible because the balance would be negative")
		InvalidBalance => RoxumRestServer.text(400, "Invalid balance")
		Database => RoxumRestServer.text(500, "Database error")
	}
}
