import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';
import '../models/student.dart';

part 'api_service.g.dart';

@RestApi(baseUrl: "http://192.168.115.1:8080")
abstract class ApiService {
  factory ApiService(Dio dio, {String baseUrl}) = _ApiService;

  @GET("/students")
  Future<List<Student>> getStudents();

  @POST("/students")
  Future<Student> addStudent(@Body() Student student);

  @PUT("/students/{id}")
  Future<Student> updateStudent(@Path("id") int id, @Body() Student student);

  @DELETE("/students/{id}")
  Future<void> deleteStudent(@Path("id") int id);
}
