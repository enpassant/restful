import Model

Link :: [].{

	Value : { path : Str, link : Model.RelLink }

	to_header : Value -> Str
	to_header = |{ path, link }| {
		method = Model.method_name(link.method)
		"${path}; rel=\"${link.rel}\"; method=\"${method}\"; type=\"${link.input}\"; accept=\"${link.output}\""
	}

	from_header : Str -> Try(List(Value), [MalformedLink(Str), UnsupportedMethod(Str)])
	from_header = |header| {
		if header.trim() == "" {
			return Ok([])
		}
		var $links = []
		for entry in header.split_on(",") {
			link = parse_entry(entry.trim())?
			$links = $links.append(link)
		}
		Ok($links)
	}

	parse_entry : Str -> Try(Value, [MalformedLink(Str), UnsupportedMethod(Str)])
	parse_entry = |entry| match entry.split_on(";") {
		[path, rel, method, input, output] if path != "" => {
			Ok({
				path,
				link: {
					rel: parameter(rel, "rel")?,
					method: Model.parse_method(parameter(method, "method")?)?,
					input: parameter(input, "type")?,
					output: parameter(output, "accept")?,
				},
			})
		}
		_ => Err(MalformedLink(entry))
	}

	parameter : Str, Str -> Try(Str, [MalformedLink(Str)])
	parameter = |part, key| match part.trim().split_on("\"") {
		[prefix, value, ""] if prefix == "${key}=" => Ok(value)
		_ => Err(MalformedLink(part))
	}

	expect {
		header = "/accounts; rel=\"accounts\"; method=\"GET\"; type=\"\"; accept=\"application/List[Account]+json\""
		from_header("${header}, ${header}").map_ok(|links| links.map(to_header)) == Ok([header, header])
	}

	expect from_header("   ") == Ok([])
	expect from_header("/; rel=\"x") == Err(MalformedLink("/; rel=\"x"))
}
