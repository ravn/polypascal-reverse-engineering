# CLion MCP Integration Rule

When the `clion-mcp_clion` MCP server is connected:

- Whenever you create, edit, or walk through focal project files in a reply, call `open_file_in_editor` (`ServerName: "clion-mcp_clion"`, `ToolName: "open_file_in_editor"`, `Arguments: {"projectPath": "/Users/ravn/work/polypascal80-ghidra", "filePath": "<relative-path>"}`) on the 1-3 most relevant file(s) so they open directly in CLion. Avoid opening more than 3 files at once unless explicitly requested.
- Whenever the user asks to view or open a file, open it directly in CLion with `open_file_in_editor`.
