# `bin/mime-email`

Construct a MIME email message from command-line options and an optional body file.

## Description

See [the CLI contract](contract.md) for options and message formatting.

## Stdin

Body text when the body operand is omitted or is `-`.

## Stdout

The MIME message, or usage text for argument errors that invoke usage.

## Stderr

Validation and runtime diagnostics.

## Exit

- `0`: The message was written successfully.
- `1`: An argument or input file failed validation.

## Function Summary

| Function | Summary |
| --- | --- |
| [`usage`](#shdox-function-1) | Print command usage and exit. |
| [`encode_str`](#shdox-function-2) | Format a display name or subject for a mail header. |
| [`encode_addr`](#shdox-function-3) | Format an address with an optional display name. |
| [`cat_body_file`](#shdox-function-4) | Copy the message body from the selected input. |
| [`get_mime_type`](#shdox-function-5) | Determine the MIME type of an attachment. |
| [`generate_boundary`](#shdox-function-6) | Generate a delimiter value for the multipart message. |
| [`print_recipients`](#shdox-function-7) | Write a recipient header with a continuation line for each additional address. |

## Function Details

<a id="shdox-function-1"></a>

### `usage`

Print command usage and exit.

#### Stdout

Usage text for the command.

#### Exit

- `1`: Argument parsing failed.

<a id="shdox-function-2"></a>

### `encode_str`

Format a display name or subject for a mail header.

#### Param

- `$1`: The text to format.

#### Stdout

ASCII alphanumeric text as supplied, or Base64 MIME encoded words labeled UTF-8.

<a id="shdox-function-3"></a>

### `encode_addr`

Format an address with an optional display name.

#### Description

Trim surrounding whitespace before splitting the display name from the final token.

#### Param

- `$1`: A bare address or a display name followed by an address.
- `$2`: The option name for diagnostics.

#### Stdout

The formatted address.

#### Stderr

A diagnostic naming the option if its value is empty after trimming.

#### Return

- `1`: The value is empty after trimming.

<a id="shdox-function-4"></a>

### `cat_body_file`

Copy the message body from the selected input.

#### Param

- `$1`: The body path, or an empty string or `-` to read standard input.

#### Stdin

The body when no body file is selected.

#### Stdout

The original body bytes.

#### Exit

- `1`: The body path is not a regular file.

<a id="shdox-function-5"></a>

### `get_mime_type`

Determine the MIME type of an attachment.

#### Param

- `$1`: The attachment path.

#### Stdout

The MIME type reported by file, or application/octet-stream when file is unavailable.

<a id="shdox-function-6"></a>

### `generate_boundary`

Generate a delimiter value for the multipart message.

#### Stdout

A boundary derived from the Unix timestamp, process ID, and Bash random value.

<a id="shdox-function-7"></a>

### `print_recipients`

Write a recipient header with a continuation line for each additional address.

#### Param

- `$1`: The header name.
- `$2`: The first formatted address, followed by any additional formatted addresses as separate arguments.

#### Stdout

The header with addresses separated by a comma, LF, and four spaces.
