import { Action, ActionPanel, List } from "@raycast/api";

const symbols = [
  ["⌘", "Command"], ["⌥", "Option"], ["⇧", "Shift"], ["⌃", "Control"],
  ["↵", "Return"], ["⇥", "Tab"], ["⎋", "Escape"], ["⌫", "Delete"],
  ["→", "Right arrow"], ["←", "Left arrow"], ["↑", "Up arrow"], ["↓", "Down arrow"],
  ["↔", "Left right arrow"], ["↗", "North east arrow"], ["—", "Em dash"],
  ["…", "Ellipsis"], ["°", "Degree"], ["±", "Plus minus"], ["×", "Multiply"],
];

export default function Command() {
  return (
    <List searchBarPlaceholder="Search by symbol or name…">
      {symbols.map(([symbol, name]) => (
        <List.Item
          key={symbol}
          title={symbol}
          subtitle={name}
          actions={
            <ActionPanel>
              <Action.CopyToClipboard title="Copy Symbol" content={symbol} />
              <Action.CopyToClipboard title="Copy Name" content={name} />
            </ActionPanel>
          }
        />
      ))}
    </List>
  );
}
