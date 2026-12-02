import { UIContext } from '@kit.ArkUI';

const prepared: WeakSet<UIContext> = new WeakSet<UIContext>();

/** ArkUI font registration is asynchronous and must not be called concurrently in a UI instance. */
export function prepareTemplateDigits(context: UIContext): boolean {
  if (prepared.has(context)) return true;
  try {
    context.getFont().registerFont({familyName: 'TemplateDigits', familySrc: $rawfile('template-digits.ttf')});
    prepared.add(context);
    return true;
  } catch (_) {
    return false;
  }
}


const coursePrepared: WeakSet<UIContext> = new WeakSet<UIContext>();
export function preparePetCourseFont(context: UIContext): boolean {
  if (coursePrepared.has(context)) return true;
  try {
    context.getFont().registerFont({familyName: 'PetCourseNumbers', familySrc: $rawfile('pet-course-numbers.ttf')});
    coursePrepared.add(context);
    return true;
  } catch (_) {
    return false;
  }
}
