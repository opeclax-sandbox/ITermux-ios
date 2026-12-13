import Foundation

/// A deliberately small tokenizer for the local built-in command interpreter.
/// This is not a POSIX shell parser: pipes, substitutions and redirections are not supported.
public enum CommandParser {
    public enum ParseError: Error, Equatable {
        case unterminatedQuote
        case trailingEscape
    }

    public static func tokenize(_ source: String) throws -> [String] {
        var tokens: [String] = []
        var current = ""
        var quote: Character?
        var escaping = false
        var tokenStarted = false

        for character in source {
            if escaping {
                current.append(character)
                escaping = false
                tokenStarted = true
                continue
            }

            if character == "\\" {
                escaping = true
                tokenStarted = true
                continue
            }

            if let activeQuote = quote {
                if character == activeQuote {
                    quote = nil
                } else {
                    current.append(character)
                }
                tokenStarted = true
                continue
            }

            if character == "\"" || character == "'" {
                quote = character
                tokenStarted = true
            } else if character.isWhitespace {
                if tokenStarted {
                    tokens.append(current)
                    current = ""
                    tokenStarted = false
                }
            } else {
                current.append(character)
                tokenStarted = true
            }
        }

        if escaping { throw ParseError.trailingEscape }
        if quote != nil { throw ParseError.unterminatedQuote }
        if tokenStarted { tokens.append(current) }
        return tokens
    }
}
