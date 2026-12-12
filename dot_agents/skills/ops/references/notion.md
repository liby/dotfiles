If authentication fails or the workspace is unclear, check the workspace and `Public API access` in `ntn doctor`. Page reads work without Workers access. When you control the browser, run `ntn login --no-browser`, confirm the matching code in the intended workspace, then run the printed poll command outside the command sandbox, because it saves the token to the macOS Keychain; a poll that fails to save still uses up the login, so start again from `ntn login --no-browser`. For interactive sign-in use `ntn login`.

A supplied page link gives you the page ID for `ntn pages get`. Otherwise search by title. The search endpoint does not index page bodies.

For a remembered topic or passage, try likely title words and synonyms in the languages used for titles. Shortlist distinct pages by title before fetching Markdown. For a single document, stop when its contents support the answer and cite the passage. A miss covers only the pages checked.

The search example lists candidate titles. For row fields or the containing document, select the requested `.properties` or `.parent.data_source_id` inside the same `map`.

```sh
ntn api v1/search "query=$title" 'filter:={"property":"object","value":"page"}' | jq -c '.results |= map({id,url,title:([.properties[]? | select(.type=="title") | .title[].plain_text] | join(""))})'
ntn pages get "$page_id" --json | jq '{url:.page.url,body:.markdown.markdown,truncated:.markdown.truncated,unknown_block_ids:.markdown.unknown_block_ids}'
```

Pass `"start_cursor=$next_cursor"` as a body field for the next search page. Check `truncated` and `unknown_block_ids` before treating Markdown as complete. To fill gaps, fetch each returned block ID with `ntn api "v1/pages/$block_id/markdown"`. Report any inaccessible content.

A row read by ID keeps its fields in `.page.properties` even when its Markdown is empty. If a requested value may be truncated (for example, a relation with `has_more`, 25 people, or 25 page/person mentions in title or rich text), paginate `ntn api "v1/pages/$page_id/properties/$property_id"` with `"start_cursor==$next_cursor"`.

For all rows or a count of an entire data source, use `ntn datasources query "$data_source_id" --json` and follow `--start-cursor`. Use `--filter` for property criteria. If a database has multiple sources, `ntn datasources resolve "$database_id" --json` lists them.

For the document containing the database, look up each distinct `.parent.data_source_id` from the matching rows with `ntn api "v1/data_sources/$data_source_id"` and follow `.database_parent`. If it points to a block, follow its parents to the containing page, if any.
