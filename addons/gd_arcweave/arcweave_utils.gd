## arcweave_utils.gd
## Utility functions for Arcweave integration
## Handles HTML to BBCode conversion and other helpers

class_name ArcweaveUtils


const CODE_HEX_COLOR = "#27b7f5"


static var _regex_mention := _compile('<span[^>]*class="[^"]*mention[^"]*"[^>]*data-id="([^"]*)"[^>]*data-label="([^"]*)"[^>]*data-type="([^"]*)"[^>]*>([^<]*)</span>')
static var _regex_mention_label := _compile('<span[^>]*class="[^"]*mention[^"]*"[^>]*data-label="([^"]*)"[^>]*>.*?</span>')
static var _regex_strip_tags := _compile("<[^>]*>")
static var _regex_pre_tag := _compile("<pre[^>]*>")
static var _regex_code_tag := _compile("<code[^>]*>")
static var _regex_p_tag := _compile("<p[^>]*>")
static var _regex_newlines := _compile("\\n{3,}") # or: \n{3,} ? I think the double is correct...
static var _regex_html_entity_dec := _compile("&#(\\d+);")
static var _regex_html_entity_hex := _compile("&#x([0-9a-fA-F]+);")
static var _regex_strip_bbcode := _compile("\\[/?[^\\]]*\\]")
static var _regex_color_span := _compile("<span[^>]*style=[\"']color:\\s*#([0-9a-fA-F]{6})[\"'][^>]*>")
static var _regex_color_font := _compile("<font[^>]*color=[\"']#([0-9a-fA-F]{6})[\"'][^>]*>")
static var _regex_script_range := _compile("(?s)<pre[^>]*>.*?</pre>|<code[^>]*>.*?</code>")


# Helper to keep the static var declarations clean
static func _compile(pattern: String) -> RegEx:
	var regex := RegEx.new()
	regex.compile(pattern)
	return regex


## Extract Arcweave component mentions from span tags
## Returns array of dictionaries with mention info: [{id, label, type, original_tag, start, end}, ...]
static func extract_mentions(s: String) -> Array:
	var mentions = []
	
	var matches = _regex_mention.search_all(s)
	for match in matches:
		mentions.append({
			"original_tag": match.get_string(0),
			"id": match.get_string(1),
			"label": match.get_string(2),
			"type": match.get_string(3),
			"content": match.get_string(4),
			"start": match.get_start(),
			"end": match.get_end(),
		})
	
	return mentions


## Replace Arcweave mentions with styled BBCode
## style_callback: func(mention_dict) -> String that returns BBCode formatting
static func replace_mentions_with_style(s: String, style_callback: Callable = Callable()) -> String:
	var mentions = extract_mentions(s)
	
	for mention in mentions:
		var replacement = mention["label"]
		
		# Apply custom styling if callback provided
		if style_callback.is_valid():
			replacement = style_callback.call(mention)
		
		s = s.replace(mention["original_tag"], replacement)
	
	return s


## Wrangle whitespace in Evaluated element text to remove blank lines.
static func normalize_string_spacing(text: String) -> String:
	var re := RegEx.new()
	re.compile("[ \t]*\n[ \t\n]*") # any run of whitespace containing a newline

	var result := ""
	var last_end := 0

	for m in re.search_all(text):
		var start := m.get_start()
		var end := m.get_end()
		result += text.substr(last_end, start - last_end)

		# Look backwards from what we've built so far to find the "real"
		# last character, skipping closing bbcode tags like [/b] or [/color]
		var before := result.rstrip(" \t")
		while before.ends_with("]"):
			var open_idx := before.rfind("[")
			if open_idx == -1:
				break
			before = before.substr(0, open_idx).rstrip(" \t")

		# Also skip trailing quote characters (so "Vega". still counts)
		while before.length() > 0 and before[before.length() - 1] in ["\"", "'", "\u201d", "\u2019"]:
			before = before.substr(0, before.length() - 1)

		var last_char := ""
		if before.length() > 0:
			last_char = before[before.length() - 1]

		var is_sentence_end := last_char in [".", "!", "?", "\u2026"] # includes ellipsis char

		if is_sentence_end:
			result += "\n\n"
		else:
			result += " "

		last_end = end

	result += text.substr(last_end)
	return result


## Strips all non-text formatting from an Arcweave content string.
static func get_plain_text(s: String) -> String:
	var cleaned_string: String = clean_string(s)
	return strip_bbcode(cleaned_string)


## Convert HTML tags from Arcweave to Godot RichTextLabel BBCode tags
static func clean_string(s: String) -> String:
	if s.is_empty():
		return s
	
	# First, handle Arcweave component mentions (preserve the label text)
	# Pattern matches: <span class="mention..." data-label="Text">...</span>
	s = _regex_mention_label.sub(s, "$1", true)  # Replace with just the label (group 1)
	
	# Replace common HTML tags with temporary placeholders
	# (to avoid them being stripped by the regex)
	s = s.replace("<strong>", "{bold}")
	s = s.replace("</strong>", "{/bold}")
	s = s.replace("<em>", "{italic}")
	s = s.replace("</em>", "{/italic}")
	
	# Handle HTML entities
	s = s.replace("&lt;", "")
	s = s.replace("&gt;", "")
	
	# Convert paragraph breaks to newlines
	s = s.replace("</p>", "\n\n")
	
	# Handle code blocks
	s = s.replace("<code>", "{code}")
	s = s.replace("</code>", "{/code}")
	
	# Remove all remaining HTML tags
	s = _regex_strip_tags.sub(s, "", true)  # true = replace all occurrences
	
	# Convert placeholders to Godot BBCode
	s = s.replace("{bold}", "[b]")
	s = s.replace("{/bold}", "[/b]")
	s = s.replace("{italic}", "[i]")
	s = s.replace("{/italic}", "[/i]")
	s = s.replace("{code}", "[color=" + CODE_HEX_COLOR + "]")
	s = s.replace("{/code}", "[/color]\n")
	
	# Trim trailing whitespace
	s = s.strip_edges(false, true)  # strip_edges(strip_begin, strip_end)
	
	return s


## Extended version with more HTML tag support
static func clean_string_extended(s: String) -> String:
	if s.is_empty():
		return s
	
	# First, handle Arcweave component mentions
	s = _regex_mention_label.sub(s, "$1", true)
	
	# Basic formatting
	s = s.replace("<strong>", "{bold}")
	s = s.replace("</strong>", "{/bold}")
	s = s.replace("<b>", "{bold}")
	s = s.replace("</b>", "{/bold}")
	
	s = s.replace("<em>", "{italic}")
	s = s.replace("</em>", "{/italic}")
	s = s.replace("<i>", "{italic}")
	s = s.replace("</i>", "{/italic}")
	
	s = s.replace("<u>", "{underline}")
	s = s.replace("</u>", "{/underline}")
	
	s = s.replace("<s>", "{strikethrough}")
	s = s.replace("</s>", "{/strikethrough}")
	
	# Headers
	s = s.replace("<h1>", "{h1}")
	s = s.replace("</h1>", "{/h1}")
	s = s.replace("<h2>", "{h2}")
	s = s.replace("</h2>", "{/h2}")
	s = s.replace("<h3>", "{h3}")
	s = s.replace("</h3>", "{/h3}")
	
	# Lists
	s = s.replace("<ul>", "{ul}")
	s = s.replace("</ul>", "{/ul}")
	s = s.replace("<ol>", "{ol}")
	s = s.replace("</ol>", "{/ol}")
	s = s.replace("<li>", "{li}")
	s = s.replace("</li>", "{/li}")
	
	# Line breaks and paragraphs
	s = s.replace("<br>", "\n")
	s = s.replace("<br/>", "\n")
	s = s.replace("<br />", "\n")
	s = s.replace("</p>", "\n\n")
	s = s.replace("<p>", "")
	
	# Code blocks
	s = s.replace("<code>", "{code}")
	s = s.replace("</code>", "{/code}")
	s = s.replace("<pre>", "{pre}")
	s = s.replace("</pre>", "{/pre}")
	
	# HTML entities
	s = s.replace("&lt;", "<")
	s = s.replace("&gt;", ">")
	s = s.replace("&amp;", "&")
	s = s.replace("&quot;", '"')
	s = s.replace("&apos;", "'")
	s = s.replace("&nbsp;", " ")
	
	# Remove all remaining HTML tags
	s = _regex_strip_tags.sub(s, "", true)
	
	# Convert placeholders to Godot BBCode
	s = s.replace("{bold}", "[b]")
	s = s.replace("{/bold}", "[/b]")
	
	s = s.replace("{italic}", "[i]")
	s = s.replace("{/italic}", "[/i]")
	
	s = s.replace("{underline}", "[u]")
	s = s.replace("{/underline}", "[/u]")
	
	s = s.replace("{strikethrough}", "[s]")
	s = s.replace("{/strikethrough}", "[/s]")
	
	s = s.replace("{h1}", "[font_size=32][b]")
	s = s.replace("{/h1}", "[/b][/font_size]\n")
	
	s = s.replace("{h2}", "[font_size=24][b]")
	s = s.replace("{/h2}", "[/b][/font_size]\n")
	
	s = s.replace("{h3}", "[font_size=18][b]")
	s = s.replace("{/h3}", "[/b][/font_size]\n")
	
	s = s.replace("{ul}", "")
	s = s.replace("{/ul}", "\n")
	s = s.replace("{ol}", "")
	s = s.replace("{/ol}", "\n")
	s = s.replace("{li}", "  • ")
	s = s.replace("{/li}", "\n")
	
	s = s.replace("{code}", "[color=" + CODE_HEX_COLOR + "]")
	s = s.replace("{/code}", "[/color]")
	
	s = s.replace("{pre}", "[code]")
	s = s.replace("{/pre}", "[/code]\n")
	
	# Trim trailing whitespace
	s = s.strip_edges(false, true)
	
	return s


## Preprocess HTML to expose Arcscript keywords for evaluation
## Arcweave wraps keywords like 'if', 'endif', 'show' in <pre><code> tags
static func preprocess_arcscript_html(html: String, narrative_style_callback: Callable = Callable(), force_all_script: bool = false) -> String:
	var processed = html
	processed = decode_html_entities(processed)

	var script_ranges = _find_script_ranges(processed)  # [{start, end}, ...] for <pre>/<code> blocks
	var mentions = extract_mentions(processed)

	# Build the output in a single left-to-right pass using each mention's
	# stable offset in the ORIGINAL (untouched) string.
	if not mentions.is_empty():
		var result := ""
		var cursor := 0
		for mention in mentions:
			result += processed.substr(cursor, mention.start - cursor)

			var in_script = force_all_script or _pos_in_ranges(mention.start, script_ranges)
			var replacement: String
			if in_script:
				# Engine requirement: Arcscript needs a quoted string literal to parse.
				replacement = '"%s"' % (mention.label if mention.type == "component" else mention.id)
			elif narrative_style_callback.is_valid():
				replacement = narrative_style_callback.call(mention)
			else:
				replacement = mention.label if mention.type == "component" else mention.id

			result += replacement
			cursor = mention.end

		result += processed.substr(cursor)
		processed = result
	
	# Strip <pre> and <code> tags (with or without attributes) that wrap Arcscript
	processed = _regex_pre_tag.sub(processed, "", true)
	processed = processed.replace("</pre>", "\n")  # Convert to newline
	
	processed = _regex_code_tag.sub(processed, "", true)
	processed = processed.replace("</code>", "")
	
	# Convert paragraph tags to newlines for the interpreter
	processed = _regex_p_tag.sub(processed, "", true)
	processed = processed.replace("</p>", "\n\n")
	
	# Handle blockquote tags
	processed = processed.replace("<blockquote>", "\n\n")
	processed = processed.replace("</blockquote>", "\n\n")
	
	# Clean up multiple consecutive newlines
	processed = _regex_newlines.sub(processed, "\n\n", true)
	
	return processed


## Returns an array of {start, end} char-offset dicts for every <pre>/<code>
## block in the string, using the SAME html the mentions were extracted from.
static func _find_script_ranges(html: String) -> Array:
	var ranges = []
	for m in _regex_script_range.search_all(html):
		ranges.append({"start": m.get_start(), "end": m.get_end()})
	return ranges


## True if pos falls inside any of the given ranges.
static func _pos_in_ranges(pos: int, ranges: Array) -> bool:
	if pos < 0:
		return false
	for r in ranges:
		if pos >= r.start and pos < r.end:
			return true
	return false


static func decode_html_entities(text: String) -> String:
	var result = text
	
	# Common HTML entities
	result = result.replace("&amp;", "&")
	result = result.replace("&lt;", "<")
	result = result.replace("&gt;", ">")
	result = result.replace("&quot;", '"')
	result = result.replace("&#39;", "'")
	result = result.replace("&apos;", "'")
	result = result.replace("&nbsp;", " ")
	
	# Numeric entities (basic support)
	var matches = _regex_html_entity_dec.search_all(result)
	for match_obj in matches:
		var code = int(match_obj.get_string(1))
		var char = char(code)
		result = result.replace(match_obj.get_string(0), char)
	
	# Hex entities
	matches = _regex_html_entity_hex.search_all(result)
	for match_obj in matches:
		var code = ("0x" + match_obj.get_string(1)).hex_to_int()
		var char = char(code)
		result = result.replace(match_obj.get_string(0), char)
	
	return result


## Strip all BBCode/formatting tags (for plain text display)
static func strip_bbcode(s: String) -> String:
	return _regex_strip_bbcode.sub(s, "", true)


## Convert color hex codes in HTML to BBCode
static func convert_color_tags(s: String) -> String:
	# Match <span style="color: #rrggbb"> or <font color="#rrggbb">
	# Handle span style colors
	var matches = _regex_color_span.search_all(s)
	for match in matches:
		var full_match = match.get_string(0)
		var color = match.get_string(1)
		s = s.replace(full_match, "[color=#" + color + "]")
	s = s.replace("</span>", "[/color]")
	
	# Handle font color
	matches = _regex_color_font.search_all(s)
	for match in matches:
		var full_match = match.get_string(0)
		var color = match.get_string(1)
		s = s.replace(full_match, "[color=#" + color + "]")
	s = s.replace("</font>", "[/color]")
	
	return s


## Find the root/base locale ISO in a project's locales array (the entry with no "base" of its own)
static func get_root_locale_iso(locales: Array) -> String:
	for locale in locales:
		if typeof(locale) == TYPE_DICTIONARY and locale.get("base", null) == null:
			return locale.get("iso", "")
	return ""


## Read a field's text directly out of a `contents` dictionary for a given locale.
## Returns "" if the item, field, or locale entry is missing, or if the text is null.
static func get_content_text(contents: Dictionary, item_id: String, field_name: String, locale_iso: String) -> String:
	if locale_iso == "":
		return ""
	
	var content_data = contents.get(item_id)
	if content_data and typeof(content_data) == TYPE_DICTIONARY:
		var field_data = content_data.get(field_name)
		if field_data and typeof(field_data) == TYPE_DICTIONARY:
			var locale_data = field_data.get(locale_iso)
			if locale_data and typeof(locale_data) == TYPE_DICTIONARY:
				var text = locale_data.get("text", "")
				return text if text else ""
	
	return ""


## Helper to apply formatting to a RichTextLabel
static func apply_to_label(label: RichTextLabel, html_text: String, use_extended: bool = false) -> void:
	if label == null:
		return
	
	var cleaned = clean_string_extended(html_text) if use_extended else clean_string(html_text)
	label.bbcode_enabled = true
	label.text = cleaned


## Parse and clean content in a single call (convenience method)
static func parse_content(content: String, extended: bool = false, parse_colors: bool = false) -> String:
	if content.is_empty():
		return content
	
	# Optionally convert color tags first
	if parse_colors:
		content = convert_color_tags(content)
	
	# Clean HTML to BBCode
	if extended:
		return clean_string_extended(content)
	else:
		return clean_string(content)
