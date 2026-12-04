/*
 * Copyright (c) 2012-2017 The ANTLR Project. All rights reserved.
 * Use of this file is governed by the BSD 3-clause license that
 * can be found in the LICENSE.txt file in the project root.
 */

package org.antlr.v4.codegen.target;

import org.antlr.v4.codegen.CodeGenerator;
import org.antlr.v4.codegen.Target;
import org.antlr.v4.codegen.model.Action;
import org.antlr.v4.codegen.model.Lexer;
import org.antlr.v4.codegen.model.SerializedATN;
import org.antlr.v4.codegen.model.chunk.ActionChunk;
import org.antlr.v4.codegen.model.chunk.ActionTemplate;
import org.antlr.v4.codegen.model.chunk.ActionText;
import org.antlr.v4.misc.CharSupport;
import org.stringtemplate.v4.AttributeRenderer;
import org.stringtemplate.v4.Interpreter;
import org.stringtemplate.v4.ST;
import org.stringtemplate.v4.STGroup;
import org.stringtemplate.v4.StringRenderer;
import org.stringtemplate.v4.misc.ObjectModelAdaptor;
import org.stringtemplate.v4.misc.STNoSuchPropertyException;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.WeakHashMap;

public class BallerinaTarget extends Target {
	/** The words that the Ballerina 2201.14.2 compiler rejects as a local variable, a field
	 *  or a method name: its lexer's keywords, less the contextual ones (collect, default,
	 *  group, key, module, natural, re, variable), plus {@code _}, plus {@code init} and
	 *  {@code self}, which compile outside a class but not inside one: a non-void method
	 *  named {@code init} is a constructor with a wrong return type, and a local or parameter
	 *  named {@code self} in a method redeclares {@code self}.
	 */
	protected static final HashSet<String> reservedWords = new HashSet<>(Arrays.asList(
		"_", "abstract", "annotation", "any", "anydata", "as", "ascending", "base16", "base64",
		"boolean", "break", "by", "byte", "check", "checkpanic", "class", "client", "commit",
		"configurable", "conflict", "const", "continue", "decimal", "descending", "distinct", "do",
		"else", "enum", "equals", "error", "external", "fail", "false", "field", "final", "float",
		"flush", "foreach", "fork", "from", "function", "future", "handle", "if", "import", "in",
		"init", "int", "is", "isolated", "join", "json", "let", "limit", "listener", "lock", "map",
		"match", "never", "new", "null", "object", "on", "order", "outer", "panic", "parameter",
		"private", "public", "readonly", "record", "remote", "resource", "retry", "return", "returns",
		"rollback", "select", "self", "service", "source", "start", "stream", "string", "table",
		"transaction", "transactional", "trap", "true", "type", "typedesc", "typeof", "var", "wait",
		"where", "while", "worker", "xml", "xmlns"
	));

	/** The escapes a Ballerina string literal accepts besides {@code \\u{...}}. */
	protected static final Map<Character, String> targetCharValueEscape;
	static {
		HashMap<Character, String> map = new HashMap<>();
		addEscapedChar(map, '\t', 't');
		addEscapedChar(map, '\n', 'n');
		addEscapedChar(map, '\r', 'r');
		addEscapedChar(map, '\"');
		addEscapedChar(map, '\\');
		targetCharValueEscape = map;
	}

	public BallerinaTarget(CodeGenerator gen) {
		super(gen);
	}

	@Override
	protected Set<String> getReservedWords() {
		return reservedWords;
	}

	@Override
	public Map<Character, String> getTargetCharValueEscape() {
		return targetCharValueEscape;
	}

	/** Ballerina's {@code \\u{...}} escape. A Ballerina string can't hold a surrogate
	 *  code point, and the literal can't name one, so a surrogate becomes U+FFFD.
	 */
	@Override
	protected void appendUnicodeEscapedCodePoint(int codePoint, StringBuilder sb) {
		if (codePoint >= Character.MIN_SURROGATE && codePoint <= Character.MAX_SURROGATE) {
			codePoint = 0xFFFD;
		}
		sb.append(String.format("\\u{%X}", codePoint));
	}

	/** The text of an escape inside a string whose value is itself displayed as an escape
	 *  (a token's literal name, which Java and Go display with the escape as text: a
	 *  backslash, {@code u00E9} for é, K112): Go's format,
	 *  preceded by a backslash so that the Ballerina string holds the escape as text.
	 */
	private static void appendDisplayedUnicodeEscape(int codePoint, StringBuilder sb) {
		String format = Character.isSupplementaryCodePoint(codePoint) ? "\\\\U%08X" : "\\\\u%04X";
		sb.append(String.format(format, codePoint));
	}

	private void appendUnicodeEscapedCodePoint(int codePoint, StringBuilder sb, boolean escape) {
		if (escape) {
			appendDisplayedUnicodeEscape(codePoint, sb);
		}
		else {
			appendUnicodeEscapedCodePoint(codePoint, sb);
		}
	}

	/** {@link Target#getTargetStringLiteralFromString(String, boolean)}, with the code point
	 *  (not its index) passed to the Unicode escape, and no exception for single quotes,
	 *  which Ballerina doesn't escape.
	 */
	@Override
	public String getTargetStringLiteralFromString(String s, boolean quoted) {
		if ( s==null ) {
			return null;
		}

		StringBuilder buf = new StringBuilder();
		if ( quoted ) {
			buf.append('"');
		}
		for (int i=0; i < s.length(); ) {
			int c = s.codePointAt(i);
			String escaped = c <= Character.MAX_VALUE ? getTargetCharValueEscape().get((char)c) : null;
			if (escaped != null) {
				buf.append(escaped);
			}
			else if (shouldUseUnicodeEscapeForCodePointInDoubleQuotedString(c)) {
				appendUnicodeEscapedCodePoint(c, buf);
			}
			else {
				buf.appendCodePoint(c);
			}
			i += Character.charCount(c);
		}
		if ( quoted ) {
			buf.append('"');
		}
		return buf.toString();
	}

	/** {@link Target#getTargetStringLiteralFromANTLRStringLiteral(CodeGenerator, String, boolean, boolean)}
	 *  for Ballerina's escapes: {@code \b} and {@code \f}, which Ballerina rejects, become
	 *  Unicode escapes, and an escaped double quote stays escaped. With
	 *  {@code escapeSpecial}, Unicode escapes are written as text in Go's format.
	 */
	@Override
	public String getTargetStringLiteralFromANTLRStringLiteral(
		CodeGenerator generator,
		String literal,
		boolean addQuotes,
		boolean escapeSpecial)
	{
		StringBuilder sb = new StringBuilder();

		if ( addQuotes ) sb.append('"');

		for (int i = 1; i < literal.length() -1; ) {
			int codePoint = literal.codePointAt(i);
			int toAdvance = Character.charCount(codePoint);
			if  (codePoint == '\\') {
				int escapedCodePoint = literal.codePointAt(i+toAdvance);
				toAdvance += Character.charCount(escapedCodePoint);
				switch (escapedCodePoint) {
					case    'n':
					case    'r':
					case    't':
					case    '\\':
						// Pass the escape through
						if (escapeSpecial && escapedCodePoint != '\\') {
							sb.append('\\');
						}
						sb.append('\\');
						sb.appendCodePoint(escapedCodePoint);
						break;

					case    'b':
					case    'f':
						if (escapeSpecial) {
							sb.append("\\\\");
							sb.appendCodePoint(escapedCodePoint);
						}
						else {
							appendUnicodeEscapedCodePoint(escapedCodePoint == 'b' ? '\b' : '\f', sb);
						}
						break;

					case    '"':
						sb.append("\\\"");
						break;

					case    'u':    // Either unnnn or u{nnnnnn}
						if (literal.charAt(i+toAdvance) == '{') {
							while (literal.charAt(i+toAdvance) != '}') {
								toAdvance++;
							}
							toAdvance++;
						}
						else {
							toAdvance += 4;
						}
						if ( i+toAdvance <= literal.length() ) { // we might have an invalid \\uAB or something
							String fullEscape = literal.substring(i, i+toAdvance);
							appendUnicodeEscapedCodePoint(
								CharSupport.getCharValueFromCharInGrammarLiteral(fullEscape),
								sb,
								escapeSpecial);
						}
						break;
					default:
						if (shouldUseUnicodeEscapeForCodePointInDoubleQuotedString(escapedCodePoint)) {
							appendUnicodeEscapedCodePoint(escapedCodePoint, sb, escapeSpecial);
						}
						else {
							sb.appendCodePoint(escapedCodePoint);
						}
						break;
				}
			}
			else {
				if (codePoint == 0x22) {
					// ANTLR doesn't escape " in literal strings,
					// but every other language needs to do so.
					sb.append("\\\"");
				}
				else if (shouldUseUnicodeEscapeForCodePointInDoubleQuotedString(codePoint)) {
					appendUnicodeEscapedCodePoint(codePoint, sb, escapeSpecial);
				}
				else {
					sb.appendCodePoint(codePoint);
				}
			}
			i += toAdvance;
		}

		if ( addQuotes ) sb.append('"');

		return sb.toString();
	}

	/** The ints per segment of a serialized ATN (E54). An ATN of at most this many ints is
	 *  one {@code int[]} literal, as in Go; a longer one is split into strings of decimal
	 *  ints, since an {@code int[]} literal with too many distinct values overflows the class
	 *  file's constant pool. 5000 ints of up to 8 characters each stay under the class
	 *  file's 65535-byte limit for one string constant.
	 */
	@Override
	public int getSerializedATNSegmentLimit() {
		return 5000;
	}

	@Override
	protected STGroup loadTemplates() {
		STGroup result = super.loadTemplates();
		if (result != null) {
			result.registerRenderer(String.class, new BallerinaStringRenderer());
			result.registerRenderer(Long.class, new BallerinaLongRenderer());
			result.registerModelAdaptor(SerializedATN.class, new SerializedATNAdaptor(getSerializedATNSegmentLimit()));
			result.registerModelAdaptor(Lexer.class, new LexerAdaptor());
		}
		return result;
	}

	/** Adds the property {@code memberMethods} to a {@link Lexer}: a map whose keys are the
	 *  names of methods declared at class-body level in the grammar's {@code @members} block
	 *  ({@code function <name>(}, with or without qualifiers like {@code public}/{@code isolated}
	 *  and with any leading quote stripped from quoted identifiers), so {@code lexerDelegations}
	 *  can omit any delegated method that {@code @members} overrides.
	 */
	protected static class LexerAdaptor extends ObjectModelAdaptor<Lexer> {
		private final Map<Lexer, Map<String, Boolean>> cache = new WeakHashMap<>();

		@Override
		public synchronized Object getProperty(Interpreter interp, ST self, Lexer model, Object property, String propertyName)
			throws STNoSuchPropertyException
		{
			if ("memberMethods".equals(propertyName)) {
				Map<String, Boolean> cached = cache.get(model);
				if (cached != null) {
					return cached;
				}
				Map<String, Boolean> methods = new HashMap<>();
				Action members = (model.file != null && model.file.namedActions != null)
					? model.file.namedActions.get("members") : null;
				if (members != null && members.chunks != null) {
					StringBuilder text = new StringBuilder();
					for (ActionChunk chunk : members.chunks) {
						if (chunk instanceof ActionText) {
							text.append(((ActionText)chunk).text);
						}
						else if (chunk instanceof ActionTemplate && ((ActionTemplate)chunk).st != null) {
							text.append(((ActionTemplate)chunk).st.render());
						}
					}
					scanMemberMethods(text.toString(), methods);
				}
				cache.put(model, methods);
				return methods;
			}
			return super.getProperty(interp, self, model, property, propertyName);
		}

		private static void scanMemberMethods(String src, Map<String, Boolean> methods) {
			int n = src.length();
			int i = 0;
			int braceDepth = 0;
			while (i < n) {
				char c = src.charAt(i);
				if (c == '/' && i + 1 < n && src.charAt(i + 1) == '/') {
					i = skipLineComment(src, i);
				}
				else if (c == '"') {
					i = skipDoubleQuotedString(src, i);
				}
				else if (c == '`') {
					i = skipBacktickTemplate(src, i);
				}
				else if (c == '{') {
					braceDepth++;
					i++;
				}
				else if (c == '}') {
					if (braceDepth > 0) {
						braceDepth--;
					}
					i++;
				}
				else if (isIdentStart(c) || c == '\'') {
					int start = i;
					i = readIdent(src, i);
					if (braceDepth == 0 && src.regionMatches(start, "function", 0, 8) && (i - start) == 8) {
						int j = skipTrivia(src, i);
						if (j < n && (isIdentStart(src.charAt(j)) || src.charAt(j) == '\'')) {
							int nameEnd = readIdent(src, j);
							int afterName = skipTrivia(src, nameEnd);
							if (afterName < n && src.charAt(afterName) == '(') {
								String name = src.substring(j, nameEnd);
								if (name.startsWith("'")) {
									name = name.substring(1);
								}
								if (!name.isEmpty()) {
									methods.put(name, Boolean.TRUE);
								}
								i = afterName + 1;
							}
						}
					}
				}
				else {
					i++;
				}
			}
		}

		private static boolean isIdentStart(char c) {
			return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || c == '_';
		}

		private static boolean isIdentPart(char c) {
			return isIdentStart(c) || (c >= '0' && c <= '9');
		}

		private static int readIdent(String src, int i) {
			int n = src.length();
			if (i < n && src.charAt(i) == '\'') {
				i++;
			}
			while (i < n && isIdentPart(src.charAt(i))) {
				i++;
			}
			return i;
		}

		private static int skipLineComment(String src, int i) {
			int n = src.length();
			i += 2;
			while (i < n && src.charAt(i) != '\n' && src.charAt(i) != '\r') {
				i++;
			}
			return i;
		}

		private static int skipDoubleQuotedString(String src, int i) {
			int n = src.length();
			i++; // opening "
			while (i < n) {
				char c = src.charAt(i);
				if (c == '\\') {
					i += 2;
				}
				else if (c == '"') {
					return i + 1;
				}
				else {
					i++;
				}
			}
			return n;
		}

		private static int skipBacktickTemplate(String src, int i) {
			int n = src.length();
			i++; // opening `
			while (i < n) {
				char c = src.charAt(i);
				if (c == '`') {
					return i + 1;
				}
				else if (c == '$' && i + 1 < n && src.charAt(i + 1) == '{') {
					i += 2;
					int interpDepth = 1;
					while (i < n && interpDepth > 0) {
						char ic = src.charAt(i);
						if (ic == '/' && i + 1 < n && src.charAt(i + 1) == '/') {
							i = skipLineComment(src, i);
						}
						else if (ic == '"') {
							i = skipDoubleQuotedString(src, i);
						}
						else if (ic == '`') {
							i = skipBacktickTemplate(src, i);
						}
						else if (ic == '{') {
							interpDepth++;
							i++;
						}
						else if (ic == '}') {
							interpDepth--;
							i++;
						}
						else {
							i++;
						}
					}
				}
				else {
					i++;
				}
			}
			return n;
		}

		private static int skipTrivia(String src, int i) {
			int n = src.length();
			while (i < n) {
				char c = src.charAt(i);
				if (Character.isWhitespace(c)) {
					i++;
				}
				else if (c == '/' && i + 1 < n && src.charAt(i + 1) == '/') {
					i = skipLineComment(src, i);
				}
				else {
					break;
				}
			}
			return i;
		}
	}

	/** Adds the property {@code segments} to a {@link SerializedATN}: its ints split into
	 *  lists of at most {@code limit}, as {@code SerializedJavaATN.getSegments} splits
	 *  Java's string. The model itself is shared with the other targets.
	 */
	protected static class SerializedATNAdaptor extends ObjectModelAdaptor<SerializedATN> {
		private final int limit;

		public SerializedATNAdaptor(int limit) {
			this.limit = limit;
		}

		@Override
		public synchronized Object getProperty(Interpreter interp, ST self, SerializedATN model, Object property, String propertyName)
			throws STNoSuchPropertyException
		{
			if ("segments".equals(propertyName)) {
				int[] serialized = model.serialized;
				List<List<Integer>> segments = new ArrayList<>();
				for (int i = 0; i < serialized.length; i += limit) {
					List<Integer> segment = new ArrayList<>();
					for (int j = i; j < Math.min(i + limit, serialized.length); j++) {
						segment.add(serialized[j]);
					}
					segments.add(segment);
				}
				return segments;
			}
			return super.getProperty(interp, self, model, property, propertyName);
		}
	}

	/** {@link StringRenderer} with one more format, {@code uncap}, which lower-cases the
	 *  first letter: Go's exported {@code NewX}/{@code XInit} names become {@code newX}/{@code xInit}.
	 *  It lower-cases the first code point, not the first {@code char}, and with
	 *  {@link Locale#ROOT}, so the result doesn't depend on the JVM's default locale.
	 */
	protected static class BallerinaStringRenderer extends StringRenderer {
		@Override
		public String toString(Object o, String formatString, Locale locale) {
			if ("uncap".equals(formatString)) {
				String s = (String)o;
				if (s.isEmpty()) {
					return s;
				}
				int n = Character.charCount(s.codePointAt(0));
				return s.substring(0, n).toLowerCase(Locale.ROOT) + s.substring(n);
			}
			return super.toString(o, formatString, locale);
		}
	}

	/** A 64-bit word (an inline bitset) with bit 63 set can't be written as a negative
	 *  literal: {@code -9223372036854775808} is out of range for Ballerina's int (E17).
	 */
	protected static class BallerinaLongRenderer implements AttributeRenderer<Long> {
		@Override
		public String toString(Long value, String formatString, Locale locale) {
			long v = value;
			if (v >= 0) {
				return Long.toString(v);
			}
			if (v == Long.MIN_VALUE) {
				return "int:MIN_VALUE";
			}
			return "(int:MIN_VALUE | " + (v & Long.MAX_VALUE) + ")";
		}
	}
}
