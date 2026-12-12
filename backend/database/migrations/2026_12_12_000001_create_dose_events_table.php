<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('dose_events', function (Blueprint $table) {
            $table->ulid('id')->primary();
            $table->foreignUlid('parent_profile_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('medicine_id')->constrained()->cascadeOnDelete();
            $table->dateTime('scheduled_at');
            $table->string('status', 16);
            $table->dateTime('taken_at')->nullable();
            $table->timestamps();

            $table->unique(['medicine_id', 'scheduled_at']);
            $table->index(['parent_profile_id', 'scheduled_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('dose_events');
    }
};
