import { CanvasElement, FridgeCard, FridgeState } from './CardSchema';
import { isPetTemplate } from './CardTemplate';
import { cardViewSnapshot } from './CardViewSnapshot';
import { isLocalPetPortrait, PetPoseAsset, petTemplatePoses } from './PetTemplatePerformance';
import { applyPetTemplatePortrait, applyPetPoseAssets } from './TemplateFactory';

export class PetAppearanceArtwork {
  portrait: string = '';
  poses: PetPoseAsset[] = [];
}

export function isPetPoseElement(element: CanvasElement): boolean {
  return element.kind === 'image' && element.text.startsWith('pet-pose-');
}

/** Legacy local portraits were generated with a reserved filename; never guess normal photos. */
export function followsPetSpace(card: FridgeCard): boolean {
  if (!isPetTemplate(card.template?.id ?? '')) return false;
  if (card.template?.petAppearance === 'space') return true;
  if (card.template?.petAppearance === 'photo') return false;
  const image = card.elements.find(el => el.kind === 'image' && !isPetPoseElement(el) && el.src.length > 0);
  if (!image) return true;
  return isLocalPetPortrait(image.src);
}

export function usePetPhoto(card: FridgeCard): void {
  if (!card.template || !isPetTemplate(card.template.id)) return;
  card.template.petAppearance = 'photo';
  card.elements = card.elements.filter(el => !isPetPoseElement(el));
}

/** Match existing asset IDs when possible; Form manifests remain stable for unchanged costumes. */
export function replacePetArtwork(card: FridgeCard, art: PetAppearanceArtwork): void {
  if (!art.portrait) return;
  const old = card.elements.find(el => el.kind === 'image' && !isPetPoseElement(el));
  const other = card.elements.filter(el => el !== old && !isPetPoseElement(el));
  applyPetTemplatePortrait(card, art.portrait, () => old?.id || card.id + '_pet');
  let poseIndex = 0;
  applyPetPoseAssets(card, art.poses, () => card.id + '_pose_' + String(poseIndex++));
  card.elements = card.elements.concat(other);
}

export function projectPetCard(card: FridgeCard, art: PetAppearanceArtwork): FridgeCard {
  if (!art.portrait || !followsPetSpace(card)) return card;
  const roles = petTemplatePoses(card.template?.id ?? '');
  const poses = art.poses.filter(pose => roles.includes(pose.pose));
  const old = card.elements.find(el => el.kind === 'image' && !isPetPoseElement(el));
  const existing = card.elements.filter(isPetPoseElement);
  if (old?.src === art.portrait && existing.length === poses.length &&
      poses.every(asset => existing.some(el => el.text === 'pet-pose-' + asset.pose + ':' && el.src === asset.src))) return card;
  const displayed = cardViewSnapshot(card);
  replacePetArtwork(displayed, art);
  return displayed;
}

export function projectPetState(state: FridgeState, art: PetAppearanceArtwork): FridgeState {
  const cards = state.cards.map(card => projectPetCard(card, art));
  if (cards.every((card, i) => card === state.cards[i])) return state;
  const projected = JSON.parse(JSON.stringify(state)) as FridgeState;
  projected.cards = cards;
  return projected;
}
