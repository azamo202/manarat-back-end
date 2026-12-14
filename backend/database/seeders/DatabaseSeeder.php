<?php

namespace Database\Seeders;

use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;

/**
 * Production-safe seeding: only makes sure an administrator account exists.
 * Run `php artisan db:seed --class=DemoSeeder` for sample content.
 */
class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        $email = mb_strtolower((string) env('ADMIN_EMAIL', 'admin@manarat.test'));

        if (User::where('email', $email)->exists()) {
            $this->command?->info("Administrator {$email} already exists — left untouched.");

            return;
        }

        $password = (string) env('ADMIN_PASSWORD', '');
        $generated = $password === '';
        $password = $generated ? Str::password(16, symbols: false) : $password;

        $admin = new User([
            'full_name' => env('ADMIN_NAME', 'مدير المنصة'),
            'email' => $email,
            'phone_number' => env('ADMIN_PHONE', '0500000000'),
            'city' => 'الرياض',
            'password' => $password,
        ]);
        $admin->is_admin = true;
        $admin->save();

        $this->command?->info("Administrator created: {$email}");
        if ($generated) {
            $this->command?->warn("Generated password (shown once, change it after login): {$password}");
        }
    }
}
