# Find the images of a visual report

Open the report from the check or the MR comment. A shared check can link to another MR, and a comment can leave images out, so read the full index:

1. In the trusted bot's raw MR note with `vrt-report` on its first line, find the suite and its `vrt-data` path. Pass only a path of the form `/uploads/<secret>/changes.json`, appended to the MR project's `projects/:id`, to `glab api`.
2. Check that the index names this project, MR, suite and capture revision. For merged results, that is the revision of the MR's head pipeline.
3. For each side of a change, match its `storyId` to an `id` in the `vrt/manifest.json` artifacts of the jobs in `jobIds`, and fetch `vrt/<file>` from the matching job. An addition or a removal has only one side.

The index also lists changes that were already accepted. If the index or an image is unavailable, use the full review page, and say what you could not inspect.
