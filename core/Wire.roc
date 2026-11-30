import Model
import OrderedJson
import "java-api.json" as java_api : Str

Wire :: [].{
	Error : [
		InvalidJson(U64),
		InvalidShape(Str),
		UnsupportedMethod(Str),
		DuplicateType(Str),
		DuplicateTransition(Str),
		UnknownMediaType(Str),
	]
	Members : List((Str, OrderedJson.Node))

	from_json : Str -> Try(Model.Api, Error)
	from_json = |source| {
		root = members(OrderedJson.parse(source)?)?
		types_container = members(field(root, "types")?)?
		type_nodes = array(field(types_container, "mediaTypes")?)?
		transition_nodes = array(field(root, "transition")?)?
		bytes = source.to_utf8()
		var $types = []
		for node in type_nodes {
			entry = decode_type(bytes, node)?
			$types = $types.append(entry)
		}
		var $transitions = []
		for node in transition_nodes {
			entry = decode_transition(bytes, node)?
			$transitions = $transitions.append(entry)
		}
		api = { types: $types, transitions: $transitions }
		_ = Model.validate(api)?
		Ok(api)
	}

	to_json : Model.Api -> Try(Str, Error)
	to_json = |api| {
		_ = Model.validate(api)?
		var $types = []
		for entry in api.types {
			encoded = encode_type(entry)?
			$types = $types.append(encoded)
		}
		var $transitions = []
		for entry in api.transitions {
			encoded = encode_transition(api, entry)?
			$transitions = $transitions.append(encoded)
		}
		types = Str.join_with($types, ",")
		transitions = Str.join_with($transitions, ",")
		Ok("{\"types\":{\"mediaTypes\":[${types}]},\"transition\":[${transitions}]}")
	}

	decode_type : List(U8), OrderedJson.Node -> Try(Model.Type, Error)
	decode_type = |bytes, node| {
		fields = members(node)?
		type_fields = fields.keep_if(|(key, _)| key == "type")
		match type_fields {
			[(_, { value: Text("TypeList"), .. }), (_, element)] => {
				element_type = decode_type(bytes, element)?
				Ok(ListType(Box.box(element_type)))
			}
			[(_, { value: Text("MediaType"), .. })] => {
				name = text_field(fields, "value")?
				structure = decode_type(bytes, field(fields, "structure")?)?
				Ok(MediaType({ name, structure: Box.box(structure) }))
			}
			[(_, { value: Text("TypeObject"), .. })] => {
				name = text_field(fields, "name")?
				content_json = OrderedJson.raw(bytes, field(fields, "content")?)
				Ok(ObjectType({ name, content_json }))
			}
			_ => Err(InvalidShape("type discriminator"))
		}
	}

	decode_transition : List(U8), OrderedJson.Node -> Try(Model.Transition, Error)
	decode_transition = |bytes, node| {
		fields = members(node)?
		context_node = field(fields, "context")?
		context_fields = members(context_node)?
		context = match text_field(context_fields, "type")? {
			"Root" => Root
			"MediaType" => match decode_type(bytes, context_node)? {
				MediaType(media) => Media(media.name)
				_ => return Err(InvalidShape("context"))
			}
			_ => return Err(InvalidShape("context"))
		}
		link = members(field(fields, "relLink")?)?
		optional_input = members(field(link, "in")?)?
		input = match text_field(optional_input, "type")? {
			"None" => ""
			"Some" => text_field(optional_input, "value")?
			_ => return Err(InvalidShape("in"))
		}
		Ok({
			name: text_field(fields, "name")?,
			context,
			link: {
				rel: text_field(link, "rel")?,
				method: Model.parse_method(text_field(link, "method")?)?,
				input,
				output: text_field(link, "out")?,
			},
		})
	}

	encode_type : Model.Type -> Try(Str, Error)
	encode_type = |entry| match entry {
		ObjectType({ name, content_json }) => {
			_ = OrderedJson.parse(content_json)?
			Ok("{\"type\":\"TypeObject\",\"name\":${Json.to_str(name)},\"content\":${content_json}}")
		}
		ListType(element) => {
			encoded = encode_type(Box.unbox(element))?
			Ok("{\"type\":\"TypeList\",\"type\":${encoded}}")
		}
		MediaType({ name, structure }) => {
			encoded = encode_type(Box.unbox(structure))?
			Ok("{\"type\":\"MediaType\",\"value\":${Json.to_str(name)},\"structure\":${encoded}}")
		}
	}

	encode_transition : Model.Api, Model.Transition -> Try(Str, Error)
	encode_transition = |api, { name, context, link }| {
		encoded_context = match context {
			Root => "{\"type\":\"Root\"}"
			Media(media) => encode_type(Model.media_type(api, media)?)?
		}
		input = if link.input == "" {
			"{\"type\":\"None\"}"
		} else {
			"{\"type\":\"Some\",\"value\":${Json.to_str(link.input)}}"
		}
		method = Json.to_str(Model.method_name(link.method))
		encoded_link = "{\"rel\":${Json.to_str(link.rel)},\"method\":${method},\"in\":${input},\"out\":${Json.to_str(link.output)}}"
		Ok("{\"name\":${Json.to_str(name)},\"context\":${encoded_context},\"relLink\":${encoded_link}}")
	}

	members : OrderedJson.Node -> Try(Members, Error)
	members = |node| match node.value {
		Object(value) => Ok(value)
		_ => Err(InvalidShape("expected object"))
	}

	array : OrderedJson.Node -> Try(List(OrderedJson.Node), Error)
	array = |node| match node.value {
		Array(value) => Ok(value)
		_ => Err(InvalidShape("expected array"))
	}

	field : Members, Str -> Try(OrderedJson.Node, Error)
	field = |fields, name| match fields.keep_if(|(key, _)| key == name) {
		[(_, value)] => Ok(value)
		_ => Err(InvalidShape(name))
	}

	text_field : Members, Str -> Try(Str, Error)
	text_field = |fields, name| match (field(fields, name)?).value {
		Text(value) => Ok(value)
		_ => Err(InvalidShape(name))
	}
}

expect {
	match Wire.from_json(java_api) {
		Ok(api) => api.types.len() == 8 and api.transitions.len() == 9
		Err(_) => False
	}
}

expect match Wire.from_json(java_api) {
	Ok(api) => Wire.to_json(api) == Ok(java_api)
	Err(_) => False
}

expect {
	source = "{\"types\":{\"mediaTypes\":[{\"type\":\"TypeObject\",\"name\":\"Árvíz\",\"content\":{\"items\":[true, false, null, -1.7e+3000, \"idézet: \\\"\"]}}]},\"transition\":[]}"
	match Wire.from_json(source) {
		Ok(api) => Wire.to_json(api) == Ok(source)
		Err(_) => False
	}
}

expect {
	source = "{\"types\":{\"mediaTypes\":[{\"type\":\"TypeList\",\"type\":{\"type\":\"TypeObject\",\"name\":\"A\",\"content\":null},\"type\":null}]},\"transition\":[]}"
	match Wire.from_json(source) {
		Err(InvalidShape("type discriminator")) => True
		_ => False
	}
}

expect {
	bad = ["[0,]", "{\"x\":01}", "\"\\q\"", "null true", "1e+", "{\"x\": true,}"]
	bad.all(
		|source| match Wire.from_json(source) {
			Err(InvalidJson(_)) => True
			_ => False
		},
	)
}
