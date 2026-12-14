import 'enums.dart';

enum Permission { confirmPayment, voidPayment, manageAccounts, backupRestore }

/// Role -> permissions. The brief says ONLY the teacher confirms payments, so [UserRole.admin]
/// (a future role) can manage accounts and backups but cannot record or void a payment.
abstract final class Permissions {
  static const _byRole = <UserRole, Set<Permission>>{
    UserRole.teacher: {Permission.confirmPayment, Permission.voidPayment, Permission.manageAccounts, Permission.backupRestore},
    UserRole.admin: {Permission.manageAccounts, Permission.backupRestore},
  };

  static bool can(UserRole role, Permission p) => _byRole[role]?.contains(p) ?? false;
}
