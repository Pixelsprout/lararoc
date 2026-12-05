# Typed rows across the host boundary

Date: 2026-12-04. Ticket: "Typed rows across the host boundary".

## Question

How does one database row become a typed Roc record that the app declares, with no decode code in the app? How does a Roc record become `Values` for an insert or an update? The answer must cover Roc 0.1.0 and `laravel-rust` 0.1.6, on sqlite and postgres.

## Sources and evidence labels

| Label | Meaning |
| --- | --- |
| **[V-src]** | Verified. A primary source states it. The source is cited. |
| **[V-exp]** | Verified. An experiment on this machine showed it (arm64 macOS). |
| **[INF]** | Inference. No source states it directly and no experiment proved it. |

Primary sources:

- Local compiler: `roc version` prints `Roc compiler version 0.1.0`. All Roc experiments ran with `roc test` or `roc check`.
- Roc builtins at tag `0.1.0`: `src/build/roc/Builtin.roc` of `github.com/roc-lang/roc`. Paths named `roc:Builtin.roc` refer to this file.
- `laravel-rust-database` 0.1.6 in `~/.cargo/registry/src/*/laravel-rust-database-0.1.6`. Paths named `db:` refer to its `src/db/` directory.
- `sqlx-sqlite` 0.9.1 and `sqlx-postgres` 0.9.1 in the same registry. Paths named `sqlite:` and `pg:` refer to their `src/` directories.
- The platform and app code in `prototype/bridge-cost/`, as the syntax model.

The experiments ran in a temporary scratch directory. The experiment code is not in this repository. The section "Experiment record" gives enough detail to repeat it.

Limits of the evidence:

- No postgres server is on this machine. Every postgres statement is **[V-src]** only.
- No host was built. The Roc side ran in `roc test`, with a pure Roc function in place of the hosted effect. The Rust side ran as a plain binary on sqlite, with Rust enums in place of the glue types.
- `roc glue` did not run for the new types. The Rust layout of the cell type is not verified.

## Short answers

1. **Decode mechanism.** Use a platform-defined decode format. The compiler derives the record parser, and the platform format supplies the cells. The app writes the record type and one type annotation. **[V-exp]**
2. **The record type is the schema.** The same derived parser, run in a probe mode with no row, returns the column names and kinds of the record type. The platform sends this shape to the host. **[V-exp]**
3. **Host read.** The host calls `try_get::<Option<T>>` by name for each column of the shape. It needs no Rust struct and no type sniffing. **[V-exp]** on sqlite, **[V-src]** on postgres.
4. **Type sniffing fails on sqlite.** sqlite reports the storage class of a value. A boolean reports `INTEGER` and a timestamp reports `TEXT`. **[V-exp]**
5. **Reverse path.** A platform-defined encode format turns a record into a list of column and cell pairs. The host maps each pair to `Values::set`. **[V-exp]** for the Roc side and for the `Values` build; the insert did not run.
6. **Nominal type.** A nominal record needs one line, `parser_for : _`. Platform types (`Timestamp`, `PasswordHash`, `Nullable`) carry their own parser. **[V-exp]**
7. **Failures.** An unsupported field type is a compile error. A missing column, a wrong type, and a NULL in a field that is not `Nullable` are run-time errors that name the column. **[V-exp]**

## 1. Roc 0.1.0: the decode mechanisms

### How derived parsers work

- **[V-src]** The compiler derives `parser_for` and `encoder_for` for records, tuples, tags, lists, and the builtin scalars. A derived parser is generic in the format. It calls methods of the format type: `parse_record_start`, `parse_record_field`, `parse_record_after_field`, `skip_record_field`, `missing_field`, `rename_field`, and one `parse_<scalar>` per scalar type. (`roc:Builtin.roc`, lines 1-58.)
- **[V-src]** "A format only needs the methods the shapes its users parse actually reach." A shape that reaches an absent method is a compile-time error. (`roc:Builtin.roc`, lines 2-6.)
- **[V-src]** The builtins hold two formats: `JsonEncoding` and `HttpHeaderEncoding`. `HttpHeaderEncoding` is 60 lines and is the model for a small format. (`roc:Builtin.roc`, lines 2066-2125.)
- **[V-exp]** A format defined in a normal Roc module works. The derived record parser accepted a platform type `Row.Format` with a platform state type `Row.State`.
- **[V-exp]** `parse_record_field` needs a full type annotation. The types `Encoding.FieldName(_shape)` and `Encoding.FieldName.FieldNames(_shape)` are nameable from a normal module.
- **[V-exp]** The format must define `rename_field : Format, Str -> Str`. The derived parser calls it. It can map a Roc field name to a column name.

### Candidate 1: the builtin `Json` from a host string

- **[V-exp]** `Json.parse` decodes a JSON object into an app-declared record with no app code. It ignores an extra key. It reads `9007199254740993` into an `I64` exactly.
- **[V-exp]** A missing key gives `Err(InvalidJson("Missing field: name"))`.
- **[V-exp]** A wrong type gives `Err(InvalidJson("Invalid JSON"))`. A `null` for a `Str` field gives the same value. The error does not name the column.
- **[V-exp]** `Nullable(a)` can read JSON `null`, if `Nullable` defines a `parser_for` that calls `parse_null` first.
- **[INF]** The host must first turn each row into JSON text. That needs the same per-column decode as the other candidates, plus a text format for each timestamp. JSON adds one encode and one parse per row and removes nothing.
- **Verdict:** it works, but the errors are poor and the host work is not smaller. Rejected.

### Candidate 2: a list of tagged values that platform code maps by field name

- **[V-src]** Roc has no reflection. Platform code cannot read the field names of a type variable, except through a derived parser.
- **[INF]** Without the derived parser, the app must write the mapping (`{ id: row.i64("id")?, ... }`). That is decode code in the app.
- **Verdict:** this candidate is the cell type of candidate 3, without the part that removes the app code. Rejected as a mechanism; kept as the wire type.

### Candidate 3: a platform-defined decode format (recommended)

The host returns each row as a list of cells. The platform format walks the cells. The compiler-derived parser of the app record drives the format.

```roc
Cell : [Null, BigInteger(I64), Text(Str), Boolean(Bool), Double(F64), Timestamp(I128)]
Kind : [BigInteger, Text, Boolean, Double, Timestamp]
Column : { name : Str, kind : Kind }
```

- **[V-exp]** One format served a full `User` model: `I64`, `Str`, `Bool`, `Nullable(Timestamp)`, and `PasswordHash` fields.
- **[V-exp]** The decode is by column name. The column order does not matter. An extra column is skipped through `skip_record_field`.
- **[V-exp]** An `I64` cell of `9007199254740993` arrives exactly. No JSON number is on the path.
- **[V-exp]** The format has two modes in one `State` type. Read mode decodes cells. Probe mode needs no row: `parse_record_field` walks `Encoding.FieldName.FieldNames.iter(fields)`, each `parse_<scalar>` records its kind and returns a dummy value. The probe returned the seven columns of `User` with the correct kinds.
- **[V-exp]** The probe returns the columns in the compiler's field order, which is alphabetical, not the source order.
- **[V-exp]** One type variable cannot carry two `parser_for` constraints for two formats. The compiler reports a type mismatch. So the probe and the read must be one format type.
- **[V-exp]** The whole chain passes `roc check` in a copy of the `bridge-cost` platform: a hosted `Host.db_select! : Str, List(Row.Column) => Try(List(List(Row.Cell)), Str)`, a platform `Db.all!`, and an app handler. `roc build` then stops only at "missing host symbols", so the compiler accepts these types at the host boundary.

### What the app writes

A row as a plain record. The annotation is the only decode code:

```roc
posts : List({ id : I64, title : Str })
posts = Db.all!("posts")?
```

A model as a nominal record, with methods. `parser_for : _` asks the compiler for the derived parser:

```roc
User := {
	id : I64,
	name : Str,
	email : Str,
	email_verified_at : Nullable(Timestamp),
	password : PasswordHash,
	created_at : Nullable(Timestamp),
}.{
	parser_for : _
}
```

- **[V-exp]** A structural record (alias or inline) gets the derived parser with no declaration.
- **[V-exp]** A nominal record (`:=`) has no `parser_for` by default. The error is "A where clause requires the parser_for method". The one line `parser_for : _` fixes it. `encoder_for : _` and `is_eq : _` work in the same way.
- **[V-exp]** A type alias cannot have methods, and a type module needs a nominal type. So a model with methods is a nominal record.
- **[V-exp]** Without the annotation on the result, the compiler reports a missing `parser_for` on an inferred open record. The message does not say "add an annotation".
- **[V-exp]** A nullable column is `Nullable(a)`. One generic `Nullable.parser_for` serves both `Row.Format` and the builtin `Json`. It calls `parse_null`, and on `Err` it calls the parser of `a`.
- **[V-exp]** A platform nominal type reads a cell through a format method. `Timestamp.parser_for` requires `fmt.parse_timestamp`; `PasswordHash.parser_for` requires `fmt.parse_str`. The app writes nothing for these.
- **[V-exp]** An app nominal type over one column (`Email := [Email(Str)]` with `parser_for : _`) does not work with this format. The derived parser needs `parse_tag_union`. The app must write a `parser_for` that calls `fmt.parse_str`, about eight lines.
- **[V-exp]** A defaulted field (`title : Str ?? "untitled"`) accepts a missing column and keeps the default.

### Failures

| Case | Result | Evidence |
| --- | --- | --- |
| Field type with no cell kind (tested: `List(Str)`, a tag union, `F64` before the format had `parse_f64`) | Compile error in the app: "A where clause requires the parse_list_start method" | [V-exp] |
| Column missing from the row | `Err(MissingColumn("name"))` from `missing_field` | [V-exp] |
| Cell of the wrong kind | `Err(WrongType({ column: "id", expected: BigInteger }))` | [V-exp] |
| NULL cell, field is not `Nullable` | `Err(UnexpectedNull("email"))` | [V-exp] |
| NULL cell, field is `Nullable(a)` | `Null` | [V-exp] |
| Wrong kind inside `Nullable(a)` | `WrongType` that names the column | [V-exp] |

- **[INF]** With the probe, the host reads each column by name before Roc sees a cell. So a missing column and a wrong type fail first in the host, as one `Framework(failure)` for the query. The Roc errors above stay as a second guard.
- **[INF]** `Db` maps `Row.Error` to `Framework(failure)` in `Laravel.Error`, so `?` works in a handler. The scratch platform did this with a `Str` message.

## 2. `laravel-rust` 0.1.6: read any column without a Rust struct

### The public surface

- **[V-src]** `AnyRow::try_get::<T: Decode>(name_or_index)`, `AnyRow::column_names()`, and `AnyRow::len()` are public. `AnyRow::value` is `pub(crate)`. (`db:neutral/row.rs`, lines 198-255.)
- **[V-src]** `Decode` is implemented for the integers, `f32`, `f64`, `bool`, `String`, `Vec<u8>`, `serde_json::Value`, `Uuid`, `Ulid`, `Decimal`, `Date`, `Time`, `DateTime`, `Timestamp`, the IP address types, `PasswordHash`, `RememberToken`, and `Option<T>` of each.
- **[V-src]** `try_get` rejects NULL for a `T` that is not an `Option`, before the native decoder runs. `Option<T>` reads NULL as `None`.
- **[V-src]** `AnyRow` is a public enum over the native `sqlx` rows, and `laravel::db::sqlx` is public. `From<SqliteRow>` and `From<PgRow>` exist.
- **[V-src]** `Builder::get::<T: FromRow>()` cannot carry a run-time shape: `FromRow::from_row(row)` is a static function with no context. The host uses `db::table(name).select(columns).into_query().select()`, which returns `Vec<AnyRow>`. **[V-exp]** This chain compiles against 0.1.6.

### Option A: `try_get::<T>` by the kind that the Roc record declares (recommended)

The host receives `List(Column)` and reads `row.try_get::<Option<T>>(name)` per column. It maps `None` to the `Null` cell.

- **[V-exp]** On sqlite, with the column types that the schema builder writes (`integer`, `varchar`, `tinyint(1)`, `real`, `datetime`), this function returned the correct cell for `BigInteger`, `Text`, `Boolean`, `Double`, `Timestamp`, and NULL.
- **[V-exp]** `try_get::<Timestamp>` on sqlite read `2024-02-29T17:47:41.123456789+00:00` as 1,709,228,861,123,456,789 nanoseconds. It also read an INTEGER of Unix seconds.
- **[V-src]** The sqlite timestamp parser is private to the framework. It accepts four text forms, an INTEGER of seconds, and a REAL Julian day. (`db:neutral/temporal.rs`, module `sqlite`.) Only `try_get` gives the host this parser.
- **[V-exp]** A missing column gives `no column found for name: nickname`. A `String` column read as `i64` gives `mismatched types; Rust type i64 (as SQL type INTEGER) is not compatible with SQL type TEXT`. Both errors name the column.
- **[V-exp]** `i64::MAX` and `9007199254740993` arrive exactly.
- **[V-src]** On postgres, `i64` reads `INT2`, `INT4`, `INT8`, and a whole `NUMERIC`. `String` reads the text types and `UUID`. `Timestamp` reads `TIMESTAMP` (as UTC) and `TIMESTAMPTZ`. `bool` reads `BOOL` only. (`db:neutral/row.rs`, `impl Decode for i64`, `String`, and the `temporal!` macro; `pg:types/str.rs`, `pg:types/bool.rs`.)

Weak checks on sqlite, all **[V-exp]**:

- `try_get::<bool>` returns `true` for any non-zero INTEGER, such as an id.
- `try_get::<Timestamp>` accepts any INTEGER in range as Unix seconds, and any REAL as a Julian day. An id column read as a timestamp gives `1970-01-01T00:00:01Z`, not an error.
- A `numeric` column (the sqlite type of a decimal) holds `19.99` as REAL. It reads as `f64` and fails as `String`.

### Option B: match on the `sqlx` type info

The host copies the logic of the private `AnyRow::value`: read `try_get_raw(index).type_info().name()` and choose the cell kind from the name.

- **[V-src]** On postgres the names are exact: `BOOL`, `INT2`, `INT4`, `INT8`, `FLOAT8`, `NUMERIC`, `TEXT`, `VARCHAR`, `TIMESTAMP`, `TIMESTAMPTZ`, `UUID`, `JSONB`. (`pg:type_info.rs`, lines 573-646; the postgres arm of `AnyRow::value` in `db:neutral/row.rs`.) **[INF]** Option B works on postgres.
- **[V-src]** On sqlite, the type info of a value that is not NULL is its storage class: `INTEGER`, `REAL`, `TEXT`, or `BLOB`. The declared column type is used only for a NULL value. (`sqlite:value.rs`, `ValueHandle::type_info`.)
- **[V-exp]** On sqlite, a `tinyint(1)` column with value 1 reports `INTEGER`. A `datetime` column reports `TEXT` for a text value, `INTEGER` for Unix seconds, and `DATETIME` only for NULL. An expression column (`count(*)`, `is_admin = 1`) has no declared type.
- **[V-src]** The private `AnyRow::value` has the same limit: on sqlite it returns an integer, a float, or a string, and never a boolean or a timestamp.
- **[INF]** So with option B on sqlite, the Roc side must turn `BigInteger(1)` into `True` and must parse timestamp text in Roc. That copies the private framework parser into Roc.

### Comparison

| Case | Option A: declared kind | Option B: type info |
| --- | --- | --- |
| Boolean in sqlite | Correct [V-exp] | Arrives as an integer [V-exp] |
| Timestamp in sqlite | Correct, framework parser [V-exp] | Arrives as text or integer [V-exp] |
| Timestamp in postgres | Correct [V-src] | Correct [V-src] |
| Integer above 2^53 | Exact `I64` [V-exp] | Exact `I64` [INF] |
| NULL | `Option<T>` gives `Null` [V-exp] | `is_null()` gives `Null` [V-src] |
| Missing column | Error that names the column [V-exp] | Not seen by the host; Roc reports it [V-exp] |
| Wrong type | Error on postgres [V-src]; weak on sqlite [V-exp] | The Roc format reports it [V-exp] |
| Needs the record shape before the query | Yes, from the probe | No |
| Depends on driver type names | No | Yes |

Option A is correct on both drivers and uses only the public API. Option B is simpler in Roc but is wrong for two common column types on sqlite, the default driver of `example-app`.

## 3. The reverse path: a Roc record to `Values`

- **[V-src]** `Values::new().set(column, value)` is public; `value` is any `impl IntoExpr`. `Value` is a public enum with variants such as `BigInteger(Option<i64>)`, `Text`, `Boolean`, `Double`, and `Timestamp`. (`db:builder/expr.rs`, lines 2038-2054; `db:neutral/value.rs`.)
- **[V-src]** `Builder::insert`, `insert_get_id(Values, &str)`, and `update(Values)` take `Values`. (`db:builder/execute.rs`, lines 695, 843, 1368.)
- **[V-src]** `IntoExpr for Option<Expr>` writes an untyped SQL `null` for `None`. A `Value` NULL is typed (`Value::Text(None)`).
- **[V-src]** The derived `encoder_for` calls `encode_record` and one `encode_<scalar>` per field on the format type. These methods take no format argument, unlike the parse methods. (`roc:Builtin.roc`, lines 1771-1881.)
- **[V-exp]** A platform encode format with a state of `{ column : Str, out : List({ column : Str, cell : Cell }) }` turned the record `{ name: "Ada", age: Value(36), nickname: Null, admin: Bool.True }` into four pairs with the correct cells. The app wrote only the record.
- **[V-exp]** One generic `Nullable.encoder_for` serves this format and the builtin `Json`. It calls `encode_null(state)` for `Null`. The same record gave `{"admin":true,"age":36,"name":"Ada","nickname":null}` through `Json.to_str`.
- **[V-exp]** A Rust function mapped the pairs to `Values`: `Null` to `None::<Expr>`, `Timestamp(nanos)` to `Timestamp::from_nanosecond`, the others to their Rust value. The result held `Expr(Null)`, `Timestamp(2024-02-29T17:47:41.123456789Z)`, and `BigInteger(9223372036854775807)`.
- **[V-exp]** `db::table(name).insert_get_id(values, "id")` compiles. It did not run, because it needs the Laravel context.
- **[INF]** The encode side needs no probe. The record value carries its own columns.
- **[INF]** A partial update is a plain record with only the changed fields, such as `{ name: "Ada" }`.

## 4. Side findings

- **[V-exp]** A nominal model with `encoder_for : _` is a JSON object through the builtin `Json`, so it can be an Inertia prop. `Json.to_str({ post, count: 2 })` gave `{"count":2.0,"post":{"id":9007199254740993,"subtitle":null,"title":"Hello"}}`.
- **[V-exp]** A model with a `PasswordHash` field cannot be a prop, because `PasswordHash` has no `encoder_for`. The compile error names the model. This is stronger than the `$hidden` list of Laravel: the whole model is refused, not only the field.
- **[V-exp]** A nominal type has no `==` unless it declares `is_eq`. `is_eq : _` derives it. `Nullable` needs an `is_eq` so that `expect` can compare a decoded record.
- **[V-exp]** The compiler crashed (SIGSEGV in type-check) on one test module. The module built a value of an opaque format type from another module and called `User.parser_for` with it. The same mistake in a platform module gave the normal error "cannot use opaque nominal type". The cause is not known.

## Recommendation

1. **Decode with a platform format.** The platform owns one format type with a read mode and a probe mode. The compiler-derived `parser_for` of the app record drives it.
2. **The record type is the column list.** Before the query, the platform runs the probe and sends `List({ name, kind })` to the host. The app declares no column types a second time.
3. **The host reads by declared kind.** For each column it calls `try_get::<Option<T>>(name)` and returns `List(List(Cell))`. The host matches no driver type names and copies no private code.
4. **The host selects only the declared columns** (`select(names)`). A missing column then fails in the database or in `try_get`, and a hidden column never leaves the database. The Query surface ticket owns this choice.
5. **Encode with a second platform format.** A record becomes a list of column and cell pairs, and the host builds `Values`. `Null` becomes an untyped SQL `null`.
6. **App rules.** A row is a plain record with an annotation, or a nominal record with `parser_for : _`. A nullable column is `Nullable(a)`. `Timestamp` and `PasswordHash` are platform nominal types. A field type with no cell kind is a compile error.
7. **Errors.** A host failure and a `Row.Error` both become `Framework(failure)`, and the message names the column.
8. **Start with five kinds:** `BigInteger`, `Text`, `Boolean`, `Double`, `Timestamp`. `example-app` needs `BigInteger`, `Text`, and `Timestamp`. Add a kind as one tag, one format method, and one host arm.

Reject the builtin `Json` as the row format, and reject type sniffing as the read method.

## Open risks

1. **No end-to-end run.** Closed on 2026-12-05 by `prototype/first-query/`: the glue types are correct except the `I128` payload, which gets a wrong Rust layout, so the timestamp cell is `{ seconds : I64, nanos : U32 }`. The text of this risk at the research date: No host returned `List(List(Cell))` to Roc. The layout of a tag union with `I128`, `F64`, and `Str` payloads in Rust glue is not verified. If `I128` is a problem, send a timestamp as `I64` seconds and `U32` nanoseconds. A prototype must close this risk.
2. **The probe uses compiler internals.** It depends on `FieldNames.iter`, on the `Field` event, and on the method names of the derived parser. Roc 0.1.0 documents these only in comments of `Builtin.roc`. A later compiler can change them.
3. **The probe runs app parsers on dummy values.** An app `parser_for` that validates its input (an `Email` that rejects `""`) fails the probe. The probe then returns no columns. The platform must report that case, or the rule must be "a custom `parser_for` does not validate".
4. **Weak type checks on sqlite.** An integer column read as `Bool` or as `Timestamp` gives a wrong value with no error. Only the compile-time checks ticket or a schema check can close this.
5. **Decimals.** No kind exists for `Decimal`. sqlite holds a `numeric` value as REAL. `example-app` uses no decimal column.
6. **Postgres is not tested.** Every postgres statement comes from the source.
7. **Field order.** The probe returns columns in alphabetical order. Nothing depends on the order today, because the decode is by name.
8. **Compiler crash.** One wrong program crashed the type checker. A developer who meets it gets no error message.
9. **Cost.** Each row is one list of cells, and the probe runs one time per query. The bridge cost result says that the value conversion is not visible in a load test, but this path was not measured.

## Experiment record

All experiments used Roc 0.1.0, `laravel-rust` 0.1.6, `sqlx` 0.9.1, arm64 macOS.

1. **Builtin `Json`.** A module with `User : { id : I64, name : Str, admin : Bool }` and `Json.parse`. Six `expect` lines passed: the exact large integer, the extra key, the missing key, and three wrong-type cases that give `InvalidJson("Invalid JSON")`.
2. **Read format.** A module `Row` with `Cell`, an opaque `State` (`columns`, `cells`, `at`), and an opaque `Format` with `rename_field`, `missing_field`, `parse_record_start` (returns `Uncounted`), `parse_record_field` (returns `TryField({ name, rest })` or `Done`), `parse_record_after_field` (returns `Continue`), `skip_record_field`, `parse_null`, `parse_i64`, `parse_str`, `parse_bool`. Five `expect` lines passed: column order, extra column, missing column, wrong type, NULL.
3. **`Nullable`.** The generic parser:

   ```roc
   parser_for : fmt -> (state -> Try({ value : Nullable(a), rest : state }, err))
   	where [
   		a.parser_for : fmt -> (state -> Try({ value : a, rest : state }, err)),
   		fmt.parse_null : fmt, state -> Try(state, err),
   	]
   ```

   Five `expect` lines passed, one of them through `Json.parse`.
4. **Probe.** In probe mode, `parse_record_field` returns `Field({ field, rest })` for item `state.at` of `List.from_iter(Encoding.FieldName.FieldNames.iter(fields))`, and stores `Encoding.FieldName.name(field)`. Each scalar method appends `{ name, kind }` and returns a dummy value. `parse_null` returns `Err`, so the inner parser runs.
5. **Full model.** `User` as above plus `is_admin : Bool`. A pure function stood for the host and answered the shape. Six `expect` lines passed: the decoded values, the kinds (through a host that answers by kind), all NULL, all text, and an empty row.
6. **Encode format.** A module `Values` with `encode_record`, `encode_i64`, `encode_str`, `encode_bool`, `encode_null`. Two `expect` lines passed.
7. **Nominal types.** `parser_for : _`, `encoder_for : _`, and `is_eq : _` on nominal types; the alias-with-methods error; an opaque (`::`) record with no `parser_for` line, which has no parser; the tag union newtype that needs `parse_tag_union`; the defaulted field.
8. **Platform check.** A copy of `prototype/bridge-cost/platform` and `app`, plus `Row`, `Values`, `Nullable`, `Timestamp`, `PasswordHash`, `Db`, two hosted functions, a `models/User.roc`, and three routes that call `Db.all!` and `Db.insert!`. `roc check app/App.roc` reported no errors. `roc build` reported only the two missing host symbols.
9. **sqlite `try_get` matrix.** A Rust binary opened `sqlite::memory:` through `laravel::db::sqlx`, created a table with the schema builder's column types, and wrapped the row in `AnyRow::from`. It printed the declared and value type info of each column, and the result of `try_get` for `i64`, `bool`, `String`, `f64`, `Timestamp`, and three `Option` types on eleven columns.
10. **Host conversions.** A second Rust binary held `fn cell(&AnyRow, &str, Kind) -> Result<Cell>` and `fn values(Vec<(String, Cell)>) -> Result<Values>`. It read six columns correctly, reported the wrong type and the missing column, and printed the `Values`. The builder chain for select and `insert_get_id` compiled and did not run.
