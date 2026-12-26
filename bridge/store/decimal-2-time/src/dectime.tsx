import { Action, ActionPanel, List } from "@raycast/api";
import { useState } from "react";

function toTime(decimal: number): string {
  const totalSeconds = Math.round(decimal * 3600);
  const hours = Math.floor(totalSeconds / 3600);
  const minutes = Math.floor((totalSeconds % 3600) / 60);
  const seconds = totalSeconds % 60;

  const pad = (n: number) => n.toString().padStart(2, "0");
  return `${pad(hours)}:${pad(minutes)}:${pad(seconds)}`;
}

function toDecimal(time: string): number {
  const parts = time.split(":");
  const hours = parseInt(parts[0] || "0", 10);
  const minutes = parseInt(parts[1] || "0", 10);
  const seconds = parseInt(parts[2] || "0", 10);
  return hours + minutes / 60 + seconds / 3600;
}

function convert(input: string): { result: string; subtitle: string } | null {
  if (/^\d{1,9}:[0-5]?\d(?::[0-5]?\d)?$/.test(input)) {
    const decimal = toDecimal(input);
    const formatted = parseFloat(decimal.toFixed(6)).toString();
    return { result: formatted, subtitle: `${input} → Decimal hours` };
  }
  if (/^(?:\d{1,9}(?:\.\d*)?|\.\d+)$/.test(input)) {
    return { result: toTime(Number(input)), subtitle: `${input} → Time` };
  }
  return null;
}

export default function Command(props: { arguments: { value: string } }) {
  const [input, setInput] = useState(props.arguments.value);
  const conversion = convert(input.trim());

  return (
    <List searchBarPlaceholder="Decimal hours or HH:MM:SS" onSearchTextChange={setInput}>
      {conversion ? (
        <List.Item
          title={conversion.result}
          subtitle={conversion.subtitle}
          actions={
            <ActionPanel>
              <Action.CopyToClipboard content={conversion.result} />
            </ActionPanel>
          }
        />
      ) : (
        <List.EmptyView title="Enter decimal hours or a time" description="For example: 1.5 or 01:30:00" />
      )}
    </List>
  );
}
