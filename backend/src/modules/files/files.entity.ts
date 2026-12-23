import { defineEntity, p } from '@mikro-orm/core';
import { BaseSchema } from '../../db/base.entity.js';
import { UserSchema } from '../users/user.entity.js';
import { GroupSchema, SplitSchema } from '../splits/splits.entity.js';

export const FILE_KINDS = ['group_photo', 'split_photo'] as const;
export type FileKind = (typeof FILE_KINDS)[number];

/** A private photo. The bytes live in the `BlobStore` under `storageKey`; reads are always access-checked. */
export const FileSchema = defineEntity({
  name: 'File',
  tableName: 'files',
  extends: BaseSchema,
  indexes: [{ properties: ['owner'] }, { properties: ['group'] }, { properties: ['split'] }],
  properties: {
    owner: () => p.manyToOne(UserSchema).deleteRule('cascade').updateRule('cascade'),
    kind: p.enum(FILE_KINDS),
    storageKey: p.string(),
    contentType: p.string(),
    bytes: p.integer(),
    /** Its place among a split's photos, as the split's form sent them. */
    position: p.integer().default(0),
    /** Set when the file is a group's photo. Null again when the group goes (the purge job removes the blob). */
    group: () => p.manyToOne(GroupSchema).deleteRule('set null').updateRule('cascade').nullable(),
    /** Set when the file belongs to a split. */
    split: () => p.manyToOne(SplitSchema).deleteRule('set null').updateRule('cascade').nullable(),
  },
});
