import { CanvasElement, FridgeCard, FridgeState } from './CardSchema';
import { isPetTemplate } from './CardTemplate';
import { cardViewSnapshot } from './CardViewSnapshot';
import { isLocalPetPortrait, PetPoseAsset, petTemplatePoses } from './PetTemplatePerformance';
import { applyPetTemplatePortrait, applyPetPoseAssets } from './TemplateFactory';

export interface PetClockSpaceFiles {
  backdrop: string;
  foreground: string;
}

export class PetAppearanceArtwork {
  roomSquare?: PetClockSpaceFiles;
  roomWide?: PetClockSpaceFiles;
  portrait: string = '';
  poses: PetPoseAsset[] = [];
}

export function followsPetClockRoom(card: FridgeCard): boolean {
  return card.template?.id === 'pet-depth-clock' && card.template?.petBackdrop === 'space';
}
export function isPetClockRoomElement(element: CanvasElement): boolean {
  return element.kind === 'image' && (element.text === 'pet-room-backdrop' || element.text === 'pet-room-foreground');
}
export function setPetClockRoomAssets(card: FridgeCard, pair: PetClockSpaceFiles): void {
  if (!pair.backdrop || !pair.foreground) return;
  const backdrop = new CanvasElement(), foreground = new CanvasElement();
  backdrop.id = card.id + '_room_bg'; backdrop.kind = 'image'; backdrop.text = 'pet-room-backdrop';
  backdrop.src = pair.backdrop; backdrop.w = 1; backdrop.h = 1;
  foreground.id = card.id + '_room_fg'; foreground.kind = 'image'; foreground.text = 'pet-room-foreground';
  foreground.src = pair.foreground; foreground.w = 1; foreground.h = 1;
  card.elements = card.elements.filter(element => !isPetClockRoomElement(element)).concat([backdrop, foreground]);
}

export function isPetPoseElement(element: CanvasElement): boolean {
  return element.kind === 'image' && element.text.startsWith('pet-pose-');
}

/** Legacy local portraits were generated with a reserved filename; never guess normal photos. */
export function followsPetSpace(card: FridgeCard): boolean {
  if (!isPetTemplate(card.template?.id ?? '')) return false;
  if (card.template?.petAppearance === 'space') return true;
  if (card.template?.petAppearance === 'photo') return false;
  const image = card.elements.find(el => el.kind === 'image' && !isPetPoseElement(el) && !isPetClockRoomElement(el) && el.src.length > 0);
  if (!image) return true;
  return isLocalPetPortrait(image.src);
}

export function usePetPhoto(card: FridgeCard): void {
  if (!card.template || !isPetTemplate(card.template.id)) return;
  card.template.petAppearance = 'photo';
  if (card.template.id === 'pet-depth-clock') card.template.petBackdrop = undefined;
  card.elements = card.elements.filter(el => !isPetPoseElement(el) && !isPetClockRoomElement(el));
}

/** Match existing asset IDs when possible; Form manifests remain stable for unchanged costumes. */
export function replacePetArtwork(card: FridgeCard, art: PetAppearanceArtwork): void {
  if (!art.portrait) return;
  const old = card.elements.find(el => el.kind === 'image' && !isPetPoseElement(el) && !isPetClockRoomElement(el));
  const other = card.elements.filter(el => el !== old && !isPetPoseElement(el));
  applyPetTemplatePortrait(card, art.portrait, () => old?.id || card.id + '_pet');
  let poseIndex = 0;
  applyPetPoseAssets(card, art.poses, () => card.id + '_pose_' + String(poseIndex++));
  card.elements = card.elements.concat(other);
}

export function projectPetCard(card: FridgeCard, art: PetAppearanceArtwork): FridgeCard {
  const room = followsPetClockRoom(card) ? (card.w / Math.max(1, card.h) >= 1.5 ? art.roomWide : art.roomSquare) : undefined;
  const roomChanged = room !== undefined && room.backdrop.length > 0 && room.foreground.length > 0 &&
    (!card.elements.some(el => el.text === 'pet-room-backdrop' && el.src === room.backdrop) ||
      !card.elements.some(el => el.text === 'pet-room-foreground' && el.src === room.foreground));
  const shouldProjectPortrait = art.portrait.length > 0 && followsPetSpace(card);
  if (!roomChanged && !shouldProjectPortrait) return card;
  const roles = petTemplatePoses(card.template?.id ?? '');
  const poses = art.poses.filter(pose => roles.includes(pose.pose));
  const old = card.elements.find(el => el.kind === 'image' && !isPetPoseElement(el) && !isPetClockRoomElement(el));
  const existing = card.elements.filter(isPetPoseElement);
  const portraitChanged = shouldProjectPortrait && (old?.src !== art.portrait || existing.length !== poses.length ||
      !poses.every(asset => existing.some(el => el.text === 'pet-pose-' + asset.pose + ':' && el.src === asset.src)));
  if (!roomChanged && !portraitChanged) return card;
  const displayed = cardViewSnapshot(card);
  if (portraitChanged) replacePetArtwork(displayed, art);
  if (roomChanged && room) setPetClockRoomAssets(displayed, room);
  return displayed;
}

export function projectPetState(state: FridgeState, art: PetAppearanceArtwork): FridgeState {
  const cards = state.cards.map(card => projectPetCard(card, art));
  if (cards.every((card, i) => card === state.cards[i])) return state;
  const projected = JSON.parse(JSON.stringify(state)) as FridgeState;
  projected.cards = cards;
  return projected;
}
