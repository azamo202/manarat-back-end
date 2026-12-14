<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AuthTest extends TestCase
{
    use RefreshDatabase;

    private array $payload = [
        'full_name' => 'طالب علم جديد',
        'phone_number' => '0551234567',
        'city' => 'الرياض',
        'email' => 'Student@Example.com',
        'password' => 'secret-pass-1',
        'password_confirmation' => 'secret-pass-1',
    ];

    public function test_register_creates_a_student_and_returns_a_token(): void
    {
        $response = $this->postJson('/api/register', $this->payload)
            ->assertCreated()
            ->assertJsonPath('user.email', 'student@example.com')
            ->assertJsonPath('user.is_admin', false)
            ->assertJsonMissingPath('user.password');

        $this->assertNotEmpty($response->json('token'));
    }

    public function test_register_cannot_grant_admin_rights(): void
    {
        $this->postJson('/api/register', $this->payload + ['is_admin' => true])->assertCreated();

        $this->assertFalse(User::firstOrFail()->is_admin);
    }

    public function test_register_validation_messages_are_arabic(): void
    {
        User::factory()->create(['email' => 'student@example.com']);

        $this->postJson('/api/register', $this->payload)
            ->assertStatus(422)
            ->assertJsonPath('errors.email.0', 'البريد الإلكتروني مسجّل مسبقاً.');

        $this->postJson('/api/register', ['password' => 'short', 'password_confirmation' => 'x'] + $this->payload)
            ->assertStatus(422)
            ->assertJsonValidationErrors(['password']);
    }

    public function test_login_is_case_insensitive_and_rejects_bad_credentials(): void
    {
        User::factory()->create(['email' => 'user@example.com', 'password' => 'correct-horse']);

        $this->postJson('/api/login', ['email' => 'USER@example.com', 'password' => 'correct-horse'])
            ->assertOk()
            ->assertJsonStructure(['user' => ['id', 'full_name', 'is_admin'], 'token']);

        $this->postJson('/api/login', ['email' => 'user@example.com', 'password' => 'wrong'])
            ->assertStatus(401)
            ->assertJsonPath('message', 'بيانات الدخول غير صحيحة.');
    }

    public function test_token_gives_access_and_logout_revokes_it(): void
    {
        $user = User::factory()->create();
        $token = $user->createToken('test')->plainTextToken;

        $this->withToken($token)->getJson('/api/user')->assertOk()->assertJsonPath('id', $user->id);
        $this->withToken($token)->postJson('/api/logout')->assertOk();

        $this->assertSame(0, $user->tokens()->count());
    }

    public function test_guests_get_a_json_401(): void
    {
        $this->getJson('/api/user')->assertStatus(401)->assertJsonStructure(['message']);
        $this->getJson('/api/quizzes')->assertStatus(401);
    }

    public function test_profile_and_password_can_be_updated(): void
    {
        $user = User::factory()->create(['password' => 'old-password']);
        Sanctum::actingAs($user);

        $this->putJson('/api/user', ['full_name' => 'اسم جديد', 'phone_number' => '0559999999', 'city' => 'جدة'])
            ->assertOk()
            ->assertJsonPath('user.full_name', 'اسم جديد');

        $this->putJson('/api/user/password', [
            'current_password' => 'wrong', 'password' => 'new-password-1', 'password_confirmation' => 'new-password-1',
        ])->assertStatus(422);

        $this->putJson('/api/user/password', [
            'current_password' => 'old-password', 'password' => 'new-password-1', 'password_confirmation' => 'new-password-1',
        ])->assertOk();

        $this->postJson('/api/login', ['email' => $user->email, 'password' => 'new-password-1'])->assertOk();
    }

    public function test_profile_update_cannot_change_role_or_email(): void
    {
        $user = User::factory()->create();
        Sanctum::actingAs($user);

        $this->putJson('/api/user', [
            'full_name' => 'اسم جديد', 'phone_number' => '0559999999', 'city' => 'جدة',
            'is_admin' => true, 'email' => 'other@example.com',
        ])->assertOk();

        $user->refresh();
        $this->assertFalse($user->is_admin);
        $this->assertNotSame('other@example.com', $user->email);
    }
}
