package com.example.duolingo_clone

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper

internal class RewardsTrialJournal(context: Context) : SQLiteOpenHelper(context, "rewards_trial_v1.db", null, 1) {
    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL("CREATE TABLE pending (scope TEXT PRIMARY KEY NOT NULL, value TEXT NOT NULL)")
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) =
        error("Unsupported trial journal version")

    private fun read(db: SQLiteDatabase, scope: String): String? =
        db.rawQuery("SELECT value FROM pending WHERE scope = ?", arrayOf(scope)).use {
            if (it.moveToFirst()) it.getString(0) else null
        }

    fun read(scope: String): String? = read(readableDatabase, scope)

    fun compareAndSet(scope: String, expected: String?, replacement: String?): Boolean {
        val db = writableDatabase
        db.beginTransaction()
        try {
            if (read(db, scope) != expected) return false
            if (replacement == null) {
                db.delete("pending", "scope = ?", arrayOf(scope))
            } else {
                val row = ContentValues().apply { put("scope", scope); put("value", replacement) }
                check(db.insertWithOnConflict("pending", null, row, SQLiteDatabase.CONFLICT_REPLACE) != -1L)
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        return true
    }
}
