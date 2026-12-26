import { Action, ActionPanel, List } from "@raycast/api";

interface EMOJI {
  icon: string;
  title: string;
}

const EMOJIS: EMOJI[] = [
  {
    icon: "😃",
    title: "I like this and I want the author to know it!",
  },
  {
    icon: "🔧",
    title: "I think this needs to be changed.",
  },
  {
    icon: "❓",
    title: "I have a question.",
  },
  {
    icon: "💭",
    title: "Let me think out loud here for a minute.",
  },
  {
    icon: "🌱",
    title: "Planting a seed for future.",
  },
  {
    icon: "📝",
    title: "This is an explanatory note.",
  },
  {
    icon: "⛏️",
    title: "This is a nitpick.",
  },
  {
    icon: "♻️",
    title: "Suggestion for refactoring.",
  },
  {
    icon: "🏕",
    title: "Here is an opportunity to leave the code cleaner than we found it.",
  },
  {
    icon: "📌",
    title: "This is a concern that is out of scope and should be staged appropriately for follow up.",
  },
];

export default function Command() {
  return (
    <List searchBarPlaceholder="Search review comments">
      <List.EmptyView title="No matching emojis" />
      {EMOJIS.map(({ icon, title }) => (
        <List.Item
          key={icon}
          title={`${icon}  ${title}`}
          actions={
            <ActionPanel>
              <Action.CopyToClipboard title="Copy Emoji" content={icon} />
            </ActionPanel>
          }
        />
      ))}
    </List>
  );
}
