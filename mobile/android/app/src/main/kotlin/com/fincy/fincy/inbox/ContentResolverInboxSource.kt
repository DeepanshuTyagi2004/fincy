package com.fincy.fincy.inbox

import android.content.ContentResolver
import android.database.Cursor
import android.provider.BaseColumns
import android.provider.Telephony

/**
 * [InboxSource] over `Telephony.Sms.Inbox`. Needs a device, so it stays thin:
 * all rules live in [InboxReader] and are tested with a fake source.
 */
class ContentResolverInboxSource(private val resolver: ContentResolver) : InboxSource {
    override fun query(beforeId: Long?, afterId: Long?, ascending: Boolean, limit: Int): InboxRows {
        // [limit] is enforced by the reader, which stops reading at the cap.
        val clauses = ArrayList<String>()
        val args = ArrayList<String>()
        if (beforeId != null) {
            clauses += "${BaseColumns._ID} < ?"
            args += beforeId.toString()
        }
        if (afterId != null) {
            clauses += "${BaseColumns._ID} > ?"
            args += afterId.toString()
        }
        val order = sortOrder(ascending)
        val cursor = resolver.query(
            Telephony.Sms.Inbox.CONTENT_URI,
            arrayOf(
                BaseColumns._ID,
                Telephony.Sms.ADDRESS,
                Telephony.Sms.BODY,
                Telephony.Sms.DATE,
            ),
            clauses.joinToString(" AND ").ifEmpty { null },
            args.toTypedArray().ifEmpty { null },
            order,
        ) ?: return EmptyRows
        return try {
            CursorRows(cursor)
        } catch (e: RuntimeException) {
            cursor.close()
            throw e
        }
    }

    override fun queryWindow(fromMillis: Long, toMillis: Long, aroundMillis: Long, limit: Int): InboxRows {
        // No LIMIT in the sort order (see [sortOrder]); the reader caps iteration.
        val cursor = resolver.query(
            Telephony.Sms.Inbox.CONTENT_URI,
            arrayOf(
                BaseColumns._ID,
                Telephony.Sms.ADDRESS,
                Telephony.Sms.BODY,
                Telephony.Sms.DATE,
            ),
            "${Telephony.Sms.DATE} BETWEEN ? AND ?",
            arrayOf(fromMillis.toString(), toMillis.toString()),
            "ABS(${Telephony.Sms.DATE} - $aroundMillis) ASC",
        ) ?: return EmptyRows
        return try {
            CursorRows(cursor)
        } catch (e: RuntimeException) {
            cursor.close()
            throw e
        }
    }

    override fun top(): InboxTopRow? {
        // Only id and date are projected: this check never touches message text.
        val cursor = resolver.query(
            Telephony.Sms.Inbox.CONTENT_URI,
            arrayOf(BaseColumns._ID, Telephony.Sms.DATE),
            null,
            null,
            sortOrder(false),
        ) ?: throw IllegalStateException("inbox-unavailable") // not "empty": a failed query must not read as nothing new
        return cursor.use {
            if (it.moveToFirst()) {
                InboxTopRow(
                    it.getLong(it.getColumnIndexOrThrow(BaseColumns._ID)),
                    it.getLong(it.getColumnIndexOrThrow(Telephony.Sms.DATE)),
                )
            } else {
                null
            }
        }
    }

    internal companion object {
        /**
         * Only column and direction: providers with strict SQL grammar reject
         * a `LIMIT` here. The reader stops iterating at its own cap.
         */
        fun sortOrder(ascending: Boolean): String =
            "${BaseColumns._ID} ${if (ascending) "ASC" else "DESC"}"
    }

    private object EmptyRows : InboxRows {
        override fun moveToNext() = false
        override fun id(): Long = error("no rows")
        override fun address(): String? = error("no rows")
        override fun body(): String = error("no rows")
        override fun date(): Long = error("no rows")
        override fun close() = Unit
    }

    private class CursorRows(private val cursor: Cursor) : InboxRows {
        private val idColumn = cursor.getColumnIndexOrThrow(BaseColumns._ID)
        private val addressColumn = cursor.getColumnIndexOrThrow(Telephony.Sms.ADDRESS)
        private val bodyColumn = cursor.getColumnIndexOrThrow(Telephony.Sms.BODY)
        private val dateColumn = cursor.getColumnIndexOrThrow(Telephony.Sms.DATE)

        override fun moveToNext() = cursor.moveToNext()
        override fun id() = cursor.getLong(idColumn)
        override fun address(): String? = cursor.getString(addressColumn)
        override fun body(): String = cursor.getString(bodyColumn) ?: ""
        override fun date() = cursor.getLong(dateColumn)
        override fun close() = cursor.close()
    }
}
