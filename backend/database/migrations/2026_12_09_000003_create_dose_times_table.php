<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('dose_times', function (Blueprint $table) {
            $table->ulid('id')->primary();
            $table->foreignUlid('medicine_id')->constrained()->cascadeOnDelete();
            $table->char('time', 5);
            $table->timestamps();

            $table->unique(['medicine_id', 'time']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('dose_times');
    }
};
