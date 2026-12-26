import { Action, ActionPanel, List } from "@raycast/api";
import { useState } from "react";

function shuffle(arr: Array<string>) {
  const array = [...arr];
  for (let i = array.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    const temp = array[i];
    array[i] = array[j];
    array[j] = temp;
  }
  return array;
}

export default function Command() {
  const [items, setItems] = useState<string[]>([]);
  const list = items.join(", ");
  function update(text: string) {
    const values = text.split(/[,\n]/).map((item) => item.trim()).filter(Boolean);
    setItems(shuffle(values));
  }

  return (
    <List searchBarPlaceholder="Separate items with commas" onSearchTextChange={update}>
      <List.EmptyView title="Enter a list to shuffle" description="For example: blue, green, red" />
      {items.map((item, index) => (
        <List.Item
          key={index}
          title={item}
          actions={
            <ActionPanel>
              <Action.CopyToClipboard title="Copy Shuffled List" content={list} />
              <Action title="Shuffle Again" onAction={() => setItems(shuffle(items))} />
              <Action.CopyToClipboard title="Copy Item" content={item} />
            </ActionPanel>
          }
        />
      ))}
    </List>
  );
}
