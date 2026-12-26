import { Action, ActionPanel, List, getPreferenceValues } from "@raycast/api";

type Arguments = { bill: string; tip: string; people: string };

export default function Command(props: { arguments: Arguments }) {
  const { bill, tip, people } = props.arguments;
  const { currency, currencyPosition } = getPreferenceValues<{ currency: string; currencyPosition: string }>();
  const billAmount = Number(bill);
  const tipPercentage = Number(tip);
  const peopleCount = Number(people);
  const tipAmount = (billAmount * tipPercentage) / 100;
  const total = billAmount + tipAmount;
  const valid = [bill, tip, people].every((value) => /^(?:\d+(?:\.\d*)?|\.\d+)$/.test(value.trim()))
    && Number.isSafeInteger(peopleCount) && peopleCount > 0 && Number.isFinite(total);

  function currencyFormatter(value: number) {
    const amount = value.toFixed(2);
    return currencyPosition === "prepend" ? `${currency}${amount}` : `${amount}${currency}`;
  }

  const results: [string, number][] = valid ? [
    ["Total per person", total / peopleCount],
    ["Tip per person", tipAmount / peopleCount],
    ["Total with tip", total],
    [`Tip (${tipPercentage}%)`, tipAmount],
  ] : [];

  return (
    <List filtering={false}>
      <List.EmptyView title="Enter a nonnegative bill and tip, and a whole number of people above zero." />
      {results.map(([label, amount]) => (
        <List.Item
          key={label}
          title={currencyFormatter(amount)}
          subtitle={label}
          actions={
            <ActionPanel>
              <Action.CopyToClipboard content={currencyFormatter(amount)} />
            </ActionPanel>
          }
        />
      ))}
    </List>
  );
}
