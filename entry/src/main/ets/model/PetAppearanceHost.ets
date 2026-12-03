import { FridgeState } from './CardSchema';
import { getLibraryPreferences } from './LibraryStorage';
import { PetProfile, loadPetProfile } from './PetProfile';
import { ensurePetPortraitFile, ensurePetPoseAssets } from './PetThumbnailCache';
import { PET_WIDGET_POSES, PetPortraitPose, petTemplatePoses } from './PetTemplatePerformance';
import { PetAppearanceArtwork, followsPetSpace, projectPetState } from './PetAppearanceProjection';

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
  if (!following.length) return state;
  try {
    const current = profile ?? await loadPetProfile(await getLibraryPreferences(context));
    const art = await loadPetArtwork(context, current, PET_WIDGET_POSES.filter(pose => following.some(card => petTemplatePoses(card.template?.id ?? '').includes(pose))));
    return projectPetState(state, art);
  } catch (_) {
    return state;
  }
}
