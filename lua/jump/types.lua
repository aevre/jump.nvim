---@meta

---@alias Jump.Mode 'search'|'word'|'line'
---@alias Jump.CharKind 'f'|'F'|'t'|'T'
---@alias Jump.CharKey Jump.CharKind|';'|','
---@alias Jump.Scope 'window'|'windows'
---@alias Jump.Direction 'both'|'forward'|'backward'
---@alias Jump.MatchKind 'exact'|'prefix'|'substring'|'noncontiguous'|'fuzzy'

---@class Jump.DoublePinyinScheme
---@field initial? table<string, string> Initial-to-key map; omitted single-letter initials keep their own key.
---@field final table<string, string> Final-to-key map, using `v` for ü. Unmapped syllables are skipped.
---@field zero? table<string, string> Entire zero-initial syllable to two-key code.

---@class Jump.InputProvider
---@field codes fun(char: string, codepoint: integer): string[] Nonempty UTF-8 alternatives; literal text is always available.
---@field query? fun(query: string): string Optional query normalization.

---@class Jump.InputConfig
---@field default? string Registered input scheme.
---@field case_sensitive? boolean

---@class Jump.MatcherConfig
---@field rank? table<Jump.MatchKind, number|false> Smaller scores win; false disables the kind.
---@field max_gap? integer Total number of skipped text characters.
---@field fuzzy? boolean Allow one literal substitution.
---@field partial? boolean Allow trailing initial or incomplete syllable.
---@field segmented? boolean Treat apostrophes as encoding boundaries.

---@class Jump.Highlights
---@field backdrop? string Highlight group for dimmed text.
---@field match? string
---@field label? string
---@field preview? string
---@field selected? string

---@class Jump.MotionOptions
---@field jumplist? boolean Save the origin in the jumplist.
---@field pos? 'start'|'end'|'range' Search motion position; Word and Line retain their own target positions.
---@field history? boolean Add a literal Vim pattern for the query to search history.
---@field register? boolean Set the search register to a literal Vim pattern for the query.
---@field nohlsearch? boolean Clear native search highlight after a jump.
---@field autojump? boolean Jump immediately when there is only one candidate.
---@field inclusive? boolean Override 'selection' for Visual range jumps.
---@field offset? integer Character offset on the destination line, ignored for ranges.

---@class Jump.Options
---@field jump? Jump.MotionOptions
---@field input? Jump.InputConfig
---@field matcher? Jump.MatcherConfig
---@field match? fun(text: string, query: string, opts: Jump.ResolvedConfig): Jump.MatchResult[] Override the matcher.
---@field highlights? Jump.Highlights
---@field scope? Jump.Scope Windows in the current tab.
---@field exclude? (string|fun(win: integer): boolean)[] Filetypes or predicates to exclude in multi-window mode.
---@field direction? Jump.Direction Relative to each window's cursor.
---@field range? [integer, integer] Inclusive 1-based visible row restriction.
---@field labels? string Unique ASCII letters or digits, most convenient first.
---@field label_style? 'overlay'|'inline' Search label display style; defaults to 'overlay'.
---@field on_no_match? 'cancel'|'jump' On a failed Search extension, cancel (default) or jump to the previous best match.
---@field max_targets? integer
---@field max_line_bytes? integer
---@field max_query_bytes? integer
---@field query? string Initial Search query or optional Word/Line filter.
---@field filter? boolean Start Word/Line in filter entry instead of selecting immediately.
---@field backdrop? boolean Dim text in scope while the session is active.
---@field prompt? boolean Echo the live query or label prefix in the message area (off by default).
---@field preview? boolean Highlight the first currently selectable candidate.
---@field multi_line? boolean Search other visible lines for Char targets.
---@field jump_labels? boolean Show labels after the first Char jump; defaults to false.
---@field count? integer Select the Nth Char target without reading a label.

---@class Jump.WordOptions : Jump.Options
---@field position? 'start'|'end' Word target position; end means the last character.
---@field pairs? string[] Empty two-character pairs to treat as Word targets, such as '()' or '""'.
---@field segment? fun(han_run: string): string[] Return a partition of the complete Han run.

---@class Jump.LineOptions : Jump.Options
---@field position? 'first'|'nonblank'|'middle'|'end'|integer Line target; numeric columns are 1-based character columns.
---@field label_position? 'gutter'|'left'|'right' Line label location; defaults to the number gutter.
---@field include_empty? boolean Include whitespace-only Line targets.
---@field include_current? boolean Include the origin window's current line.

---@class Jump.SearchOptions : Jump.Options

---@class Jump.CharOptions : Jump.Options
---@field kind Jump.CharKey

---@class Jump.JumpOptions : Jump.Options
---@field mode Jump.Mode Jump mode selected by the unified entry point.

---@class Jump.Config : Jump.Options
---@field search? Jump.SearchOptions
---@field word? Jump.WordOptions
---@field line? Jump.LineOptions
---@field char? Jump.CharOptions
---@field treesitter? Jump.Options

---@class Jump.ResolvedConfig : Jump.Options
---@field position? 'start'|'end'|'range'|'first'|'nonblank'|'middle'|integer
---@field label_position? 'gutter'|'left'|'right'
---@field pairs? string[] Empty two-character pairs to treat as Word targets.
---@field jump Jump.MotionOptions
---@field input { default: string, case_sensitive: boolean }
---@field matcher { rank: table<Jump.MatchKind, number|false>, max_gap: integer, fuzzy: boolean, partial: boolean, segmented: boolean }
---@field highlights { match: string, label: string, preview: string, selected: string, backdrop: string? }
---@field scope Jump.Scope
---@field exclude (string|fun(win: integer): boolean)[]
---@field direction Jump.Direction
---@field labels string
---@field max_targets integer
---@field max_line_bytes integer
---@field max_query_bytes integer

---@class Jump.MatchResult
---@field col integer Zero-based byte offset (inclusive).
---@field end_col integer Zero-based byte offset (exclusive).
---@field kind Jump.MatchKind
---@field score number
---@field scheme string `literal` or the registered encoding name.

---@class Jump.Target
---@field buf integer
---@field win integer
---@field row integer Zero-based buffer row.
---@field col integer Zero-based byte column of jump.
---@field type Jump.Mode|'char'|'treesitter'
---@field node_range? [integer, integer, integer, integer] End-exclusive Tree-sitter range.
---@field match? Jump.MatchResult Highlight range relative to the complete line.
---@field label? string

---@class Jump.View
---@field win integer
---@field buf integer
---@field row integer Cursor row, zero-based.
---@field col integer Cursor byte column.
---@field first integer First visible row, zero-based.
---@field last integer Exclusive end row.
---@field first_col? integer First backdrop byte column on the cursor row.
---@field last_col? integer Exclusive backdrop byte column on the cursor row.
---@field skip table<integer, boolean> Folded rows.
---@field lines string[]
---@field tick integer
