import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/dio_client.dart';
import '../models/contact_dto.dart';

abstract class ContactsRemoteDataSource {
  Future<UsersPageDto> fetchUsers({required int limit, required int skip});

  Future<UsersPageDto> searchUsers({
    required String query,
    required int limit,
    required int skip,
    CancelToken? cancelToken,
  });

  Future<ContactDto?> fetchUserById(int id);

  /// Returns the simulated remote id assigned by DummyJSON.
  Future<int?> createUser(Map<String, dynamic> payload);

  Future<void> updateUser(int id, Map<String, dynamic> payload);

  Future<void> deleteUser(int id);
}

class ContactsRemoteDataSourceImpl implements ContactsRemoteDataSource {
  ContactsRemoteDataSourceImpl(this._dioClient);

  final DioClient _dioClient;

  Dio get _dio => _dioClient.instance;

  @override
  Future<UsersPageDto> fetchUsers({required int limit, required int skip}) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiConstants.usersEndpoint,
        queryParameters: {'limit': limit, 'skip': skip},
      );
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        throw const AppException(ParseFailure());
      }
      return UsersPageDto.fromJson(data);
    } on DioException catch (e) {
      throw AppException(DioClient.mapDioException(e));
    } on AppException {
      rethrow;
    } catch (_) {
      throw const AppException(ParseFailure());
    }
  }

  @override
  Future<UsersPageDto> searchUsers({
    required String query,
    required int limit,
    required int skip,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiConstants.searchUsersEndpoint,
        queryParameters: {'q': query, 'limit': limit, 'skip': skip},
        cancelToken: cancelToken,
      );
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        throw const AppException(ParseFailure());
      }
      return UsersPageDto.fromJson(data);
    } on DioException catch (e) {
      throw AppException(DioClient.mapDioException(e));
    } on AppException {
      rethrow;
    } catch (_) {
      throw const AppException(ParseFailure());
    }
  }

  @override
  Future<ContactDto?> fetchUserById(int id) async {
    try {
      final response = await _dio.get<dynamic>(ApiConstants.userByIdEndpoint(id));
      return ContactDto.tryFromJson(response.data);
    } on DioException catch (e) {
      throw AppException(DioClient.mapDioException(e));
    } catch (_) {
      throw const AppException(ParseFailure());
    }
  }

  @override
  Future<int?> createUser(Map<String, dynamic> payload) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiConstants.addUserEndpoint,
        data: payload,
      );
      final data = response.data;
      if (data is Map<String, dynamic>) {
        final rawId = data['id'];
        if (rawId is int) return rawId;
        if (rawId is num) return rawId.toInt();
      }
      return null;
    } on DioException catch (e) {
      throw AppException(DioClient.mapDioException(e));
    }
  }

  @override
  Future<void> updateUser(int id, Map<String, dynamic> payload) async {
    try {
      await _dio.put<dynamic>(
        ApiConstants.userByIdEndpoint(id),
        data: payload,
      );
    } on DioException catch (e) {
      throw AppException(DioClient.mapDioException(e));
    }
  }

  @override
  Future<void> deleteUser(int id) async {
    try {
      await _dio.delete<dynamic>(ApiConstants.userByIdEndpoint(id));
    } on DioException catch (e) {
      throw AppException(DioClient.mapDioException(e));
    }
  }
}

