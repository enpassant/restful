Model :: [].{

	Method : [Head, Get, Put, Delete]
	Context : [Root, Media(Str)]
	Type := [ObjectType({ name : Str, content_json : Str }), ListType(Box(Type)), MediaType({ name : Str, structure : Box(Type) })]
	RelLink : { rel : Str, method : Method, input : Str, output : Str }
	Transition : { name : Str, context : Context, link : RelLink }
	Api : { types : List(Type), transitions : List(Transition) }

	api_media_type = "application/RestAPI+json"
	api_type : Type
	api_type = MediaType({ name: api_media_type, structure: Box.box(ObjectType({ name: "RESTful API", content_json: "\"\"" })) })
	api_transition : Transition
	api_transition = { name: "api", context: Root, link: { rel: "", method: Get, input: "", output: api_media_type } }

	method_name : Method -> Str
	method_name = |method| match method {
		Head => "HEAD"
		Get => "GET"
		Put => "PUT"
		Delete => "DELETE"
	}

	parse_method : Str -> Try(Method, [UnsupportedMethod(Str)])
	parse_method = |name| match name {
		"HEAD" => Ok(Head)
		"GET" => Ok(Get)
		"PUT" => Ok(Put)
		"DELETE" => Ok(Delete)
		_ => Err(UnsupportedMethod(name))
	}

	media_type : Api, Str -> Try(Type, [UnknownMediaType(Str)])
	media_type = |api, name| {
		for entry in api.types {
			match entry {
				MediaType(media) => if media.name == name {
					return Ok(entry)
				}
				_ => {}
			}
		}
		Err(UnknownMediaType(name))
	}

	transition : Api, Str -> Try(Transition, [UnknownTransition(Str)])
	transition = |api, name| {
		for entry in api.transitions {
			if entry.name.caseless_ascii_equals(name) {
				return Ok(entry)
			}
		}
		Err(UnknownTransition(name))
	}

	permits : Api, Context, RelLink -> Bool
	permits = |api, context, link| api.transitions.any(|entry| entry.context == context and entry.link == link)

	validate : Api -> Try({}, [DuplicateType(Str), DuplicateTransition(Str), UnknownMediaType(Str)])
	validate = |api| {
		var $type_names = []
		for entry in api.types {
			name = match entry {
				ObjectType(object) => object.name
				MediaType(media) => media.name
				ListType(_) => ""
			}
			if name != "" {
				if $type_names.contains(name) {
					return Err(DuplicateType(name))
				}
				$type_names = $type_names.append(name)
			}
		}
		var $transition_names = []
		for entry in api.transitions {
			key = entry.name.with_ascii_lowercased()
			if $transition_names.contains(key) {
				return Err(DuplicateTransition(entry.name))
			}
			$transition_names = $transition_names.append(key)
			match entry.context {
				Root => {}
				Media(name) => {
					_ = media_type(api, name)?
					{}
				}
			}
			if entry.link.input != "" {
				_ = media_type(api, entry.link.input)?
			}
			_ = media_type(api, entry.link.output)?
		}
		Ok({})
	}
}

expect {
	api = { types: [Model.api_type], transitions: [Model.api_transition] }
	Model.transition(api, "API") == Ok(Model.api_transition)
		and Model.permits(api, Root, Model.api_transition.link)
		and !Model.permits(api, Media(Model.api_media_type), Model.api_transition.link)
}

expect {
	api = { types: [Model.api_type], transitions: [Model.api_transition, { ..Model.api_transition, name: "API" }] }
	Model.validate(api) == Err(DuplicateTransition("API"))
}

expect {
	link = { ..Model.api_transition.link, output: "application/Unknown+json" }
	api = { types: [Model.api_type], transitions: [{ ..Model.api_transition, link }] }
	Model.validate(api) == Err(UnknownMediaType("application/Unknown+json"))
}
