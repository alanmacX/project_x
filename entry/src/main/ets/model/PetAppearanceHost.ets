import { FridgeState } from './CardSchema';
import { getLibraryPreferences } from './LibraryStorage';
import { PetProfile, loadPetProfile } from './PetProfile';
import { ensurePetPortraitFile, ensurePetPoseAssets, ensurePetClockSpaceFiles, petRoomSystemDark } from './PetThumbnailCache';
import { PET_WIDGET_POSES, PetPortraitPose, petTemplatePoses } from './PetTemplatePerformance';
import { PetAppearanceArtwork, followsPetClockRoom, followsPetSpace, projectPetState } from './PetAppearanceProjection';

export async function loadPetArtwork(context: Context, profile: PetProfile, poses: PetPortraitPose[],
  shouldAbort?: () => boolean): Promise<PetAppearanceArtwork> {
  const art = new PetAppearanceArtwork();
  if (shouldAbort && shouldAbort()) return art;
  art.portrait = await ensurePetPortraitFile(context.resourceManager, context.filesDir, profile);
  if (shouldAbort && shouldAbort()) return art;
  if (poses.length) art.poses = await ensurePetPoseAssets(context.resourceManager, context.filesDir, profile, poses, shouldAbort);
  return art;
}

/** Resolve the current profile at delivery time, independently of which canvas the user last opened. */
export async function projectCurrentPet(state: FridgeState, context: Context, profile?: PetProfile): Promise<FridgeState> {
  const following = state.cards.filter(followsPetSpace);
  const rooms = state.cards.filter(followsPetClockRoom);
  if (!following.length && !rooms.length) return state;
  try {
    const current = profile ?? await loadPetProfile(await getLibraryPreferences(context));
    const art = following.length
      ? await loadPetArtwork(context, current, PET_WIDGET_POSES.filter(pose => following.some(card => petTemplatePoses(card.template?.id ?? '').includes(pose))))
      : new PetAppearanceArtwork();
    if (rooms.length) {
      const dark = petRoomSystemDark(context.resourceManager, state.systemDark === true);
      await loadPetClockRooms(context, current, dark,
        rooms.some(card => card.w / Math.max(1, card.h) < 1.5), rooms.some(card => card.w / Math.max(1, card.h) >= 1.5), art);
    }
    return projectPetState(state, art);
  } catch (_) {
    return state;
  }
}

/** Use the same aspect-specific room pair for editor, gallery and Form; a missing
 * render leaves the card's last good pair in place. */
export async function loadPetClockRooms(context: Context, profile: PetProfile, dark: boolean,
  square: boolean, wide: boolean, art: PetAppearanceArtwork,shouldAbort:()=>boolean=()=>false): Promise<void> {
  if (square&&!shouldAbort()) {
    try { art.roomSquare = await ensurePetClockSpaceFiles(context.resourceManager, context.filesDir, profile, dark, false); } catch (_) {}
  }
  if (wide&&!shouldAbort()) {
    try { art.roomWide = await ensurePetClockSpaceFiles(context.resourceManager, context.filesDir, profile, dark, true); } catch (_) {}
  }
}
