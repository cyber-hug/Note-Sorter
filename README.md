# Note Sorter

Review exported notes one at a time on your Mac. Pick the ones you want to use again, then copy them to a folder or an Obsidian vault. **Your original files and Apple Notes stay untouched.**

Already have HTML or Markdown files? Start with **Open and check your notes**.

## Export from Apple Notes

1. In Notes, choose an account and folder. Clear the search box and check how many notes you expect.
2. For a batch, open [Exporter by Chintan Ghate](https://apps.apple.com/us/app/exporter/id1099120373). Choose **HTML** for image previews. Check the folder filters and export to a new, empty folder.
3. Wait for the export to finish. Check the summary for failed or filtered notes. Keep the folders and attachments together.

For one note, select it in Notes. If your Mac offers [File → Export To → Markdown](https://support.apple.com/guide/notes/import-export-and-print-notes-not201900c07/mac), choose it, give the copy a distinct filename, and click **Save**.

## Open and check your notes

Open **Note Sorter.app** and click **Open folder**. Choose the folder containing your HTML or Markdown files, such as `iCloud/Notes`. Unzip the export first if needed. Note Sorter includes subfolders.

- **Check the count.** Select **All** and clear the search box. In “1 of 250,” 250 is the total. Compare it with the same folders in Notes. Each supported file gets a card, so an HTML index can add an extra one.
- **Same title?** Exporter says it gives matching files different names. Note Sorter shows each file separately. In **All**, search for a distinctive phrase from each original. Check the path at the top of the card. Click the card to compare the full text and images.
- **Missing a note?** Check the folder in Finder and Exporter’s summary. Try a fresh export in another folder or save that note separately. Keep your first export intact.

## Review at your own pace

Start in **Unreviewed**. The arrows beside the card let you browse without deciding.

- **Pick ♥** or swipe right to flag a note for copying.
- **Later ?** sets it aside. Return to the **Later** tab whenever you like.
- **Archive ×** or swipe left to leave it where it is and mark it reviewed.
- **Undo** reverses your last choice. Any copies you’ve made stay in place.

You can stop anytime. Reopen **the same folder** to resume. Moving the folder or renaming files can make notes appear unreviewed again.

## Copy your picks

1. Open **Picks** and clear the search to see your choices. **Copy picks** includes every pick you haven’t copied yet, even those hidden by search.
2. Click **Copy picks**, choose a local folder, and confirm. Keep the source and destination separate. Neither can be inside the other. Choose an unsynced folder to keep copies on this Mac.
3. Each batch gets a new subfolder. Check the report for skipped notes or missing media, then click **Show folder**.

**Using Obsidian?** A [vault](https://help.obsidian.md/vault) is the folder where Obsidian keeps your notes. Choose that folder as the destination. If you already copied a batch elsewhere, use Finder to copy the whole batch folder and paste it into your vault. This keeps attachments together. Changing destinations won’t make Note Sorter copy those picks again.

## What gets copied

- **HTML** becomes one Markdown (`.md`) file per note. Formatting can change. Note Sorter tries to copy supported embedded images and local attachments inside the export folder. It doesn’t download remote files. Missing media may appear as placeholders. Open a copy to check important images.
- **Markdown** files keep their contents and folder structure. Note Sorter doesn’t gather linked files, so some links or images may need attention.
