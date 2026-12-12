<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('pairing_codes', function (Blueprint $table) {
            $table->char('short_code_hash', 64)->nullable()->after('code_hash')->index();
        });
    }

    public function down(): void
    {
        Schema::table('pairing_codes', function (Blueprint $table) {
            $table->dropIndex(['short_code_hash']);
            $table->dropColumn('short_code_hash');
        });
    }
};
