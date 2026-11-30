import core.Model
import core.Wire

Accounts :: [].{
	Account : { name : Str, accountNumber : Str, balance : F64 }
	ChangeName : { currentName : Str, newName : Str }
	Deposit : { sourceAccount : Str, amount : F64 }
	Withdraw : { targetAccount : Str, amount : F64 }

	account_media = "application/Account+json"
	list_media = "application/List[Account]+json"
	name_media = "application/Name+json"
	change_media = "application/ChangeName+json"
	deposit_media = "application/Deposit+json"
	withdraw_media = "application/Withdraw+json"

	api : Model.Api
	api = {
		account = media(account_media, object("Account", "(name: Name, accountNumber: AccountNumber, balance: Double)"))
		{
			types: [
				Model.api_type,
				account,
				media(list_media, ListType(Box.box(account))),
				media(name_media, object("Name", "String")),
				media(change_media, object("ChangeName", "(currentName: Name, newName: Name)")),
				media(deposit_media, object("Deposit", "(sourceAccount: AccountNumber, amount: Double)")),
				media(withdraw_media, object("Withdraw", "(targetAccount: AccountNumber, amount: Double)")),
				object("AccountNumber", "String"),
			],
			transitions: [
				Model.api_transition,
				transition("listAccounts", Model.api_media_type, "accounts", Get, "", list_media),
				transition("newAccount", list_media, "new", Put, name_media, account_media),
				transition("getAccount", list_media, "item", Get, "", account_media),
				transition("deleteAccount", account_media, "delete", Delete, "", account_media),
				transition("modifyAccountName", account_media, "changeName", Put, name_media, account_media),
				transition("modifyAccountName2", account_media, "changeName", Put, change_media, account_media),
				transition("deposit", account_media, "deposit", Put, deposit_media, account_media),
				transition("withdraw", account_media, "withdraw", Put, withdraw_media, account_media),
			],
		}
	}

	object : Str, Str -> Model.Type
	object = |name, content| ObjectType({ name, content_json: Json.to_str(content) })

	media : Str, Model.Type -> Model.Type
	media = |name, structure| MediaType({ name, structure: Box.box(structure) })

	transition : Str, Str, Str, Model.Method, Str, Str -> Model.Transition
	transition = |name, context, rel, method, input, output| { name, context: Media(context), link: { rel, method, input, output } }
}

expect {
	account : Accounts.Account
	account = { name: "Árvíztűrő", accountNumber: "00042", balance: 12.5 }
	match Json.to_str_try(account) {
		Ok(encoded) => encoded.contains("\"accountNumber\":\"00042\"") and Json.parse(encoded) == Ok(account)
		Err(_) => False
	}
}

expect {
	match Wire.to_json(Accounts.api) {
		Ok(source) => match Wire.from_json(source) {
			Ok(api) => api.transitions.len() == 9
				and api.transitions.keep_if(|entry| entry.link.rel == "changeName").map(|entry| entry.link.input) == [Accounts.name_media, Accounts.change_media]
			Err(_) => False
		}
		Err(_) => False
	}
}
