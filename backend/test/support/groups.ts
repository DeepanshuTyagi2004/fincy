import type { EntityManager } from '@mikro-orm/postgresql';
import { GroupMemberSchema } from '../../src/modules/splits/splits.entity.js';

/** Makes `userId` a current member of the group directly (the API only adds people through invites). */
export async function addMember(em: EntityManager, groupId: string, userId: string): Promise<void> {
  em.create(GroupMemberSchema, { group: groupId, user: userId } as never);
  await em.flush();
}
