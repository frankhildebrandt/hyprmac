/** Colours for source code of any common language. A line is enough to recognise its parts. */
const words = new Set(`abstract actor as async await bool break case catch class const continue def default defer do elif else
end enum except export extends extension false final finally fn for foreach from func function go guard if impl implements
import in init inout int interface internal is lambda let local loop match mod module mut new nil none not null None True False
nonisolated operator or and override package pass private protected protocol pub public raise return self Self sealed select
static string struct super switch then this throw throws trait true try type typealias typeof undefined unless until use
using var void where while with yield SELECT FROM WHERE JOIN ON GROUP BY ORDER INSERT INTO VALUES UPDATE SET DELETE CREATE
TABLE AND OR NOT NULL AS LIMIT`.split(/\s+/))

/** Comments need a space after # and --, because both also occur inside of expressions. */
const parts = /(?<note>\/\/.*|\/\*.*?(?:\*\/|$)|(?<=^|\s)(?:#|--)(?:\s.*|$))|(?<text>"(?:\\.|[^"\\])*"?|'(?:\\.|[^'\\])*'|`(?:\\.|[^`\\])*`?)|(?<number>(?<![\w.])\d[\w.]*)|(?<name>[\p{L}_$][\p{L}\d_$]*)|(?<rest>\s+|.)/gu

/** Split a line into texts with a kind: word, text, number, note or none. */
export function tokens(line) {
  return [...line.matchAll(parts)].map(({ 0: text, groups }) => {
    const kind = ['note', 'text', 'number'].find(name => groups[name] !== undefined)
    return { text, kind: kind ?? (words.has(text) ? 'word' : undefined) }
  })
}
