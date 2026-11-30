import core.Model
import http.Header
import http.Method

HttpSupport :: [].{
	header : List(Header.Header), Str -> Str
	header = |headers, name| {
		for entry in headers {
			if entry.name.caseless_ascii_equals(name) {
				return entry.value
			}
		}
		""
	}

	media_type : Str -> Str
	media_type = |value| (value.split_on(";").get(0) ?? "").trim()

	method : Model.Method -> Method.Method
	method = |value| match value {
		Head => Method.HEAD
		Get => Method.GET
		Put => Method.PUT
		Delete => Method.DELETE
	}
}
