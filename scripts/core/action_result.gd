class_name ActionResult
extends RefCounted
## Uniform return value for every gameplay command.
## Systems validate and return failure() instead of asserting, so UI and
## simulation bots can react to invalid actions without crashing.

var ok: bool = false
var error_code: StringName = &""
var message: String = ""
var data: Dictionary = {}


static func success(payload: Dictionary = {}) -> ActionResult:
	var result := ActionResult.new()
	result.ok = true
	result.data = payload
	return result


static func failure(code: StringName, text: String = "") -> ActionResult:
	var result := ActionResult.new()
	result.ok = false
	result.error_code = code
	result.message = text
	return result
