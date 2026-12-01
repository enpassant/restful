import accounts.Accounts
import client.RestClient
import pf.Stdout

AccountDemo :: [].{
	run! = |url, primitives| {
		base = RestClient.config(url)
		log!("Request GET api")
		session = RestClient.connect!({ ..base, credentials: |_| "Basic YWRtaW46eHh4" }, primitives)?
		log_response!("api", session.root)
		log!("Request GET accounts")
		listed = RestClient.get!(session, session.root, "accounts")?
		log_response!("accounts", listed.state)
		_accounts : List(Accounts.Account)
		_accounts = RestClient.data(listed.state) ? InvalidAccountJson
		log!("Request HEAD accounts")
		prepared = RestClient.head!(listed.session, session.root, "accounts")?
		log_response!("accounts", prepared.state)
		log!("Request PUT new")
		created = RestClient.put!(prepared.session, prepared.state, "new", Accounts.name_media, "Teszt Elek")?
		log_response!("new", created.state)
		initial : Accounts.Account
		initial = RestClient.data(created.state) ? InvalidAccountJson
		_ = require(created.state.status == 201 and initial.balance == 0, "create account")?
		deposit : Accounts.Deposit
		deposit = { sourceAccount: "12345678", amount: 3200 }
		log!("Request PUT deposit")
		funded = RestClient.put!(created.session, created.state, "deposit", Accounts.deposit_media, deposit)?
		log_response!("deposit", funded.state)
		withdraw : Accounts.Withdraw
		withdraw = { targetAccount: "87654321", amount: 1200 }
		log!("Request PUT withdraw (insufficient funds)")
		_ = expect_status(RestClient.put!(funded.session, funded.state, "withdraw", Accounts.withdraw_media, { ..withdraw, amount: 999999 }), 400)?
		log!("Response withdraw (insufficient funds) HTTP 400 (expected)")
		log!("Request PUT withdraw")
		withdrawn = RestClient.put!(funded.session, funded.state, "withdraw", Accounts.withdraw_media, withdraw)?
		log_response!("withdraw", withdrawn.state)
		change : Accounts.ChangeName
		change = { currentName: "Teszt Elek", newName: "Árvíztűrő Tükörfúrógép" }
		log!("Request PUT changeName (conditional)")
		renamed = RestClient.put!(withdrawn.session, withdrawn.state, "changeName", Accounts.change_media, change)?
		log_response!("changeName (conditional)", renamed.state)
		account : Accounts.Account
		account = RestClient.data(renamed.state) ? InvalidAccountJson
		_ = require(account.name == change.newName and account.balance == 2000, "change name and verify balance")?
		log!("Request PUT changeName")
		changed = RestClient.put!(renamed.session, renamed.state, "changeName", Accounts.name_media, "Új Név")?
		log_response!("changeName", changed.state)
		log!("Request DELETE delete")
		deleted = RestClient.delete!(changed.session, changed.state, "delete")?
		log_response!("delete", deleted.state)
		removed : Accounts.Account
		removed = RestClient.data(deleted.state) ? InvalidAccountJson
		_ = require(removed.accountNumber == initial.accountNumber and removed.name == "Új Név", "delete account")?
		log!("Request DELETE delete (already deleted)")
		_ = expect_status(RestClient.delete!(deleted.session, changed.state, "delete"), 404)?
		log!("Response delete (already deleted) HTTP 404 (expected)")
		log!("Account workflow succeeded with balance ${account.balance.to_str()} before deletion")
		Ok({})
	}

	log! : Str => {}
	log! = |message| Stdout.line!("[account-client] ${message}") ?? {}

	log_response! : Str, RestClient.State => {}
	log_response! = |operation, state| {
		status = state.status.to_str()
		log!("Response ${operation} HTTP ${status} (${state.media_type})")
	}

	require : Bool, Str -> Try({}, [UnexpectedResult(Str)])
	require = |condition, description| if condition {
		Ok({})
	} else {
		Err(UnexpectedResult(description))
	}

	expect_status : Try(success, RestClient.Error), U16 -> Try({}, [UnexpectedStatus(U16), ClientError(RestClient.Error)])
	expect_status = |result, expected| match result {
		Err(HttpError({ status, .. })) if status == expected => Ok({})
		Err(err) => Err(ClientError(err))
		Ok(_) => Err(UnexpectedStatus(expected))
	}
}
