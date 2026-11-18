import { util } from '@kit.ArkTS';
import {
  buildPrivateLibraryArchive,
  verifyAndStagePrivateArchive,
  readArchiveTextFromUri,
  copyBytesToPickerUri
} from './PrivateLibraryArchive';

@Concurrent
export function exportPrivateArchiveJob(
  valuesJson: string,
  filesDir: string,
  targetUri: string
): string {
  const values = JSON.parse(valuesJson) as Record<string, string>;
  const archiveText = buildPrivateLibraryArchive(values, filesDir);
  const bytes = new util.TextEncoder().encodeInto(archiveText);
  copyBytesToPickerUri(targetUri, bytes);
  return String(bytes.byteLength);
}

@Concurrent
export function importPrivateArchiveJob(
  sourceUri: string,
  filesDir: string,
  existingValuesJson: string
): string {
  const archiveText = readArchiveTextFromUri(sourceUri);
  const existingValues = JSON.parse(existingValuesJson) as Record<string, string>;
  const result = verifyAndStagePrivateArchive(archiveText, filesDir, existingValues);
  return JSON.stringify(result);
}
