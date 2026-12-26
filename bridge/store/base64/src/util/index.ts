import { Clipboard, closeMainWindow, showToast, Toast } from "@raycast/api";

export const update = async (props: { contents: string } | { error: unknown }) => {
  if ("contents" in props) {
    await Clipboard.copy(props.contents);
    await closeMainWindow();
    await showToast(Toast.Style.Success, "Copied to clipboard");
  } else {
    await closeMainWindow();
    await showToast(Toast.Style.Failure, typeof props.error === "string" ? props.error : "Check your clipboard text.");
  }
};
