import { Action, ActionPanel, List } from "@raycast/api";

type Arguments = { value1: string; value2: string };

function calculate(value1: number, value2: number) {
  const results: { title: string; value: string }[] = [];
  function add(title: string, value: number, suffix = "") {
    if (Number.isFinite(value)) results.push({ title, value: `${value.toFixed(2)}${suffix}` });
  }
  function change(oldValue: number, newValue: number) {
    const percent = ((newValue - oldValue) / oldValue) * 100;
    const direction = percent > 0 ? " increase" : percent < 0 ? " decrease" : "";
    add(`From ${oldValue} to ${newValue}`, Math.abs(percent), `%${direction}`);
  }

  add(`${value1}% of ${value2}`, (value1 / 100) * value2);
  add(`${value2}% of ${value1}`, (value2 / 100) * value1);
  add(`${value1} as a percentage of ${value2}`, (value1 / value2) * 100, "%");
  add(`${value2} as a percentage of ${value1}`, (value2 / value1) * 100, "%");
  add("Percentage difference", Math.abs((value1 - value2) / (value1 / 2 + value2 / 2)) * 100, "%");
  change(value1, value2);
  change(value2, value1);
  return results;
}

export default function PercentageCalculator(props: { arguments: Arguments }) {
  const { value1, value2 } = props.arguments;
  const valid = [value1, value2].every((value) => /^(?:\d+(?:\.\d*)?|\.\d+)$/.test(value.trim()));
  const results = valid ? calculate(Number(value1), Number(value2)) : [];
  const allResults = results.map(({ title, value }) => `${title}: ${value}`).join("\n");

  return (
    <List searchBarPlaceholder="Filter calculations">
      <List.EmptyView title={results.length ? "No matching calculations" : "Enter two nonnegative numbers."} />
      {results.map(({ title, value }, index) => (
        <List.Item
          key={index}
          title={value}
          subtitle={title}
          actions={
            <ActionPanel>
              <Action.CopyToClipboard title="Copy Result" content={value} />
              <Action.CopyToClipboard title="Copy Full Text" content={`${title}: ${value}`} />
              <Action.CopyToClipboard title="Copy All Results" content={allResults} />
            </ActionPanel>
          }
        />
      ))}
    </List>
  );
}
