# The API format includes duplicate object keys. Keep members in wire order.
OrderedJson :: [].{
	Node := { start : U64, end : U64, value : [Object(List((Str, Node))), Array(List(Node)), Text(Str), Scalar] }
	Error : [InvalidJson(U64)]
	Parsed : { node : Node, next : U64 }

	parse : Str -> Try(Node, Error)
	parse = |source| {
		bytes = source.to_utf8()
		result = value_at(bytes, 0, 0)?
		end = whitespace(bytes, result.next)
		if end == bytes.len() {
			Ok(result.node)
		} else {
			Err(InvalidJson(end))
		}
	}

	slice : List(U8), U64, U64 -> Str
	slice = |bytes, start, end| Str.from_utf8_lossy(bytes.sublist({ start, len: end - start }))

	raw : List(U8), Node -> Str
	raw = |bytes, node| slice(bytes, node.start, node.end)

	at : List(U8), U64 -> U8
	at = |bytes, index| bytes.get(index) ?? 0

	whitespace : List(U8), U64 -> U64
	whitespace = |bytes, index| {
		var $next = index
		while [9, 10, 13, 32].contains(at(bytes, $next)) {
			$next = $next + 1
		}
		$next
	}

	string_at : List(U8), U64 -> Try({ text : Str, next : U64 }, Error)
	string_at = |bytes, start| {
		if at(bytes, start) != 34 {
			return Err(InvalidJson(start))
		}
		var $index = start + 1
		while $index < bytes.len() {
			match at(bytes, $index) {
				34 => {
					next = $index + 1
					text : Str
					text = Json.parse(slice(bytes, start, next)) ? |_| InvalidJson(start)
					return Ok({ text, next })
				}
				92 => {
					$index = $index + 2
				}
				_ => {
					$index = $index + 1
				}
			}
		}
		Err(InvalidJson(start))
	}

	value_at : List(U8), U64, U64 -> Try(Parsed, Error)
	value_at = |bytes, index, depth| {
		start = whitespace(bytes, index)
		if depth > 128 {
			return Err(InvalidJson(start))
		}
		(value, end) = match at(bytes, start) {
			123 => {
				(members, next) = object_at(bytes, start + 1, depth + 1)?
				(Object(members), next)
			}
			91 => {
				(items, next) = array_at(bytes, start + 1, depth + 1)?
				(Array(items), next)
			}
			34 => {
				parsed = string_at(bytes, start)?
				(Text(parsed.text), parsed.next)
			}
			116 => (Scalar, literal(bytes, start, "true")?)
			102 => (Scalar, literal(bytes, start, "false")?)
			110 => (Scalar, literal(bytes, start, "null")?)
			_ => (Scalar, number_at(bytes, start)?)
		}
		Ok({ node: Node.{ start, end, value }, next: end })
	}

	object_at : List(U8), U64, U64 -> Try((List((Str, Node)), U64), Error)
	object_at = |bytes, index, depth| {
		var $next = whitespace(bytes, index)
		var $members = []
		if at(bytes, $next) == 125 {
			return Ok(([], $next + 1))
		}
		while $next < bytes.len() {
			key = string_at(bytes, $next)?
			colon = whitespace(bytes, key.next)
			if at(bytes, colon) != 58 {
				return Err(InvalidJson(colon))
			}
			item = value_at(bytes, colon + 1, depth)?
			$members = $members.append((key.text, item.node))
			delimiter = whitespace(bytes, item.next)
			match at(bytes, delimiter) {
				125 => return Ok(($members, delimiter + 1))
				44 => {
					$next = whitespace(bytes, delimiter + 1)
				}
				_ => return Err(InvalidJson(delimiter))
			}
		}
		Err(InvalidJson($next))
	}

	array_at : List(U8), U64, U64 -> Try((List(Node), U64), Error)
	array_at = |bytes, index, depth| {
		var $next = whitespace(bytes, index)
		var $items = []
		if at(bytes, $next) == 93 {
			return Ok(([], $next + 1))
		}
		while $next < bytes.len() {
			item = value_at(bytes, $next, depth)?
			$items = $items.append(item.node)
			delimiter = whitespace(bytes, item.next)
			match at(bytes, delimiter) {
				93 => return Ok(($items, delimiter + 1))
				44 => {
					$next = delimiter + 1
				}
				_ => return Err(InvalidJson(delimiter))
			}
		}
		Err(InvalidJson($next))
	}

	literal : List(U8), U64, Str -> Try(U64, Error)
	literal = |bytes, index, token| {
		expected = token.to_utf8()
		if bytes.sublist({ start: index, len: expected.len() }) == expected {
			Ok(index + expected.len())
		} else {
			Err(InvalidJson(index))
		}
	}

	digits : List(U8), U64 -> U64
	digits = |bytes, index| {
		var $next = index
		while at(bytes, $next) >= 48 and at(bytes, $next) <= 57 {
			$next = $next + 1
		}
		$next
	}

	number_at : List(U8), U64 -> Try(U64, Error)
	number_at = |bytes, index| {
		start = if at(bytes, index) == 45 {
			index + 1
		} else {
			index
		}
		var $next = if at(bytes, start) == 48 {
			start + 1
		} else {
			digits(bytes, start)
		}
		if $next == start {
			return Err(InvalidJson(start))
		}
		if at(bytes, $next) == 46 {
			fraction = $next + 1
			$next = digits(bytes, fraction)
			if $next == fraction {
				return Err(InvalidJson(fraction))
			}
		}
		if [69, 101].contains(at(bytes, $next)) {
			exponent = $next + 1
			first_digit = if [43, 45].contains(at(bytes, exponent)) {
				exponent + 1
			} else {
				exponent
			}
			$next = digits(bytes, first_digit)
			if $next == first_digit {
				return Err(InvalidJson(first_digit))
			}
		}
		Ok($next)
	}
}
