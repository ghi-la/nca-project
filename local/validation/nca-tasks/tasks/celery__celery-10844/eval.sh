#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff a5ac9c42c66c7c6d7eddca7dffd5f37712d8e1c2
git checkout a5ac9c42c66c7c6d7eddca7dffd5f37712d8e1c2 -- t/integration/test_tasks.py t/unit/app/test_app.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/t/integration/test_tasks.py b/t/integration/test_tasks.py
index ad6277b3f15..e807135bb27 100644
--- a/t/integration/test_tasks.py
+++ b/t/integration/test_tasks.py
@@ -16,11 +16,12 @@
 from celery.worker import state as worker_state
 
 from .conftest import TEST_BACKEND, get_active_redis_channels, get_redis_connection
-from .tasks import (ClassBasedAutoRetryTask, ExpectedException, add, add_ignore_result, add_not_typed, add_pydantic,
-                    add_pydantic_string_annotations, fail, fail_unpickleable, print_unicode, reject_then_succeed,
-                    reject_without_requeue, retry, retry_once, retry_once_headers, retry_once_priority,
-                    retry_unpickleable, return_properties, return_request_time_limits, second_order_replace1,
-                    sleeping, soft_time_limit_must_exceed_time_limit, task_with_declared_time_limits)
+from .tasks import (AddParameterModel, ClassBasedAutoRetryTask, ExpectedException, add, add_ignore_result,
+                    add_not_typed, add_pydantic, add_pydantic_string_annotations, fail, fail_unpickleable,
+                    print_unicode, reject_then_succeed, reject_without_requeue, retry, retry_once,
+                    retry_once_headers, retry_once_priority, retry_unpickleable, return_properties,
+                    return_request_time_limits, second_order_replace1, sleeping,
+                    soft_time_limit_must_exceed_time_limit, task_with_declared_time_limits)
 
 TIMEOUT = 10
 
@@ -205,6 +206,22 @@ def test_pydantic_string_annotations(self, manager):
             assert result.ready() is True
             assert result.successful() is True
 
+    @flaky
+    def test_pydantic_model_arguments(self, manager):
+        """Tests task call with Pydantic models passed by the caller."""
+        results = []
+        for i in range(10):
+            results.append([i + i, add_pydantic.delay(AddParameterModel(x=i, y=i))])
+        results.append([4, add_pydantic.apply_async(kwargs={'data': AddParameterModel(x=2, y=2)})])
+        results.append([6, add_pydantic.s(AddParameterModel(x=3, y=3)).delay()])
+        results.append([8, add_pydantic_string_annotations.delay(AddParameterModel(x=4, y=4))])
+        for expected, result in results:
+            value = result.get(timeout=10)
+            assert value == {'result': expected}
+            assert result.status == 'SUCCESS'
+            assert result.ready() is True
+            assert result.successful() is True
+
     @flaky
     def test_timeout(self, manager):
         """Testing timeout of getting results from tasks."""
diff --git a/t/unit/app/test_app.py b/t/unit/app/test_app.py
index 5624a0458a0..39cbb850b5f 100644
--- a/t/unit/app/test_app.py
+++ b/t/unit/app/test_app.py
@@ -18,10 +18,10 @@
 
 import pytest
 from kombu import Exchange, Queue
-from kombu.exceptions import LimitExceeded
+from kombu.exceptions import EncodeError, LimitExceeded
 from pydantic import BaseModel
 from pydantic import BaseModel as PydanticBaseModel
-from pydantic import ValidationInfo, model_validator
+from pydantic import ConfigDict, Field, SecretStr, ValidationInfo, model_validator
 from vine import promise
 
 from celery import Celery, _state
@@ -79,6 +79,16 @@ def __reduce_args__(self):
         return super().__reduce_args__()
 
 
+class StringAnnotationModel(BaseModel):
+    """Model used in string annotations.
+
+    Declared at module level because ``typing.get_type_hints()`` can only
+    resolve string annotations from the module's globals.
+    """
+
+    value: int
+
+
 class test_module:
 
     def test_default_app(self):
@@ -1038,6 +1048,427 @@ def task(arg: ArgModel) -> RetModel:
             assert task({'value': 1}) == {'value': datetime(2024, 5, 14, tzinfo=timezone.utc)}
             check.assert_called_once_with(ArgModel(value=1))
 
+    def test_task_with_pydantic_with_models_passed_by_caller(self):
+        """Test that models passed when calling a task are sent as dicts."""
+
+        class ArgModel(BaseModel):
+            value: int
+
+        class KwargModel(BaseModel):
+            value: datetime
+
+        with self.Celery() as app:
+            @app.task(pydantic=True)
+            def task(arg: ArgModel, kwarg: Optional[KwargModel] = None):
+                pass
+
+            with patch.object(app, 'send_task') as send_task:
+                task.delay(ArgModel(value=1), kwarg=KwargModel(value=datetime(2024, 5, 14, tzinfo=timezone.utc)))
+                task.apply_async((ArgModel(value=2),), {'kwarg': None})
+                task.s(ArgModel(value=3)).delay()
+
+            sent = [call.args[1:3] for call in send_task.call_args_list]
+            assert sent == [
+                (({'value': 1},), {'kwarg': {'value': '2024-05-14T00:00:00Z'}}),
+                (({'value': 2},), {'kwarg': None}),
+                (({'value': 3},), {}),
+            ]
+
+    def test_task_with_pydantic_with_models_passed_by_caller_eager(self):
+        """Test that models passed by the caller survive serialization in eager mode."""
+
+        class Model(BaseModel):
+            value: timedelta
+
+        with self.Celery() as app:
+            app.conf.task_always_eager = True
+            check = Mock()
+
+            @app.task(pydantic=True)
+            def task(arg: Model) -> Model:
+                check(arg)
+                return Model(value=arg.value * 2)
+
+            assert task.delay(Model(value=timedelta(days=1))).get() == {'value': 'P2D'}
+            check.assert_called_once_with(Model(value=timedelta(days=1)))
+
+    def test_task_with_pydantic_with_models_passed_by_caller_dump_kwargs(self):
+        """Test that pydantic_dump_kwargs is also used for models passed by the caller."""
+
+        class ArgModel(BaseModel):
+            value: int = Field(alias='Value')
+
+        with self.Celery() as app:
+            app.conf.task_always_eager = True
+            check = Mock()
+
+            # The model is only valid by alias, so the round trip needs by_alias=True
+            @app.task(pydantic=True, pydantic_dump_kwargs={'by_alias': True})
+            def task(arg: ArgModel):
+                check(arg)
+
+            task.delay(ArgModel(Value=1)).get()
+            check.assert_called_once_with(ArgModel(Value=1))
+
+    def test_task_without_pydantic_does_not_dump_models(self):
+        """Test that models passed to a task without pydantic=True are left alone."""
+
+        class ArgModel(BaseModel):
+            value: int
+
+        with self.Celery() as app:
+            @app.task
+            def task(arg):
+                pass
+
+            arg = ArgModel(value=1)
+            with patch.object(app, 'send_task') as send_task:
+                task.delay(arg)
+
+            assert send_task.call_args.args[1] == (arg,)
+
+    def test_task_with_pydantic_with_pickle_does_not_dump_models(self):
+        """Test that models are sent as they are when the pickle serializer is used."""
+
+        class ArgModel(BaseModel):
+            value: int
+
+        with self.Celery() as app:
+            @app.task(pydantic=True, serializer='pickle')
+            def pickle_task(arg: ArgModel):
+                pass
+
+            @app.task(pydantic=True)
+            def json_task(arg: ArgModel):
+                pass
+
+            arg = ArgModel(value=1)
+            with patch.object(app, 'send_task') as send_task:
+                pickle_task.delay(arg)
+                json_task.apply_async((arg,), serializer='pickle')
+
+            first, second = (call.args[1][0] for call in send_task.call_args_list)
+            assert first is arg
+            assert second is arg
+
+    def test_task_with_pydantic_with_json_hook_does_not_dump_models(self):
+        """Test that models defining kombu's __json__ hook are left to it."""
+
+        class ArgModel(BaseModel):
+            value: int = Field(alias='Value')
+
+            def __json__(self):
+                return self.model_dump(mode='json', by_alias=True)
+
+        with self.Celery() as app:
+            app.conf.task_always_eager = True
+            check = Mock()
+
+            # Dumping without by_alias=True would fail validation on the worker
+            @app.task(pydantic=True)
+            def task(arg: ArgModel):
+                check(arg)
+
+            task.delay(ArgModel(Value=1)).get()
+            check.assert_called_once_with(ArgModel(Value=1))
+
+    def test_task_with_pydantic_with_unserializable_model(self):
+        """Test that a model model_dump() can't serialize still raises EncodeError."""
+
+        class Thing:
+            pass
+
+        class ArgModel(BaseModel):
+            model_config = ConfigDict(arbitrary_types_allowed=True)
+            thing: Thing
+
+        with self.Celery() as app:
+            app.conf.task_always_eager = True
+
+            @app.task(pydantic=True)
+            def task(arg: ArgModel):
+                pass
+
+            with pytest.raises(EncodeError):
+                task.delay(ArgModel(thing=Thing()))
+
+    def test_task_with_pydantic_with_invalid_args_type(self):
+        """Test that args and kwargs of the wrong type still raise TypeError."""
+
+        class ArgModel(BaseModel):
+            value: int
+
+        with self.Celery() as app:
+            @app.task(pydantic=True)
+            def task(arg: ArgModel):
+                pass
+
+            @app.task(pydantic=True, typing=False)
+            def unchecked_task(arg: ArgModel):
+                pass
+
+            with pytest.raises(TypeError, match='task args must be a list or tuple'):
+                task.apply_async({'value': 1})
+            with pytest.raises(TypeError, match='task keyword arguments must be a mapping'):
+                unchecked_task.apply_async((), [('arg', ArgModel(value=1))])
+
+    def test_task_with_pydantic_with_masked_or_excluded_fields(self):
+        """Test that models losing values in model_dump() still raise EncodeError."""
+
+        class SecretModel(BaseModel):
+            secret: SecretStr
+
+        class ExcludeModel(BaseModel):
+            value: int = Field(0, exclude=True)
+
+        with self.Celery() as app:
+            app.conf.task_always_eager = True
+            check = Mock()
+
+            @app.task(pydantic=True)
+            def task(secret: Optional[SecretModel] = None, exclude: Optional[ExcludeModel] = None):
+                check(secret, exclude)
+
+            # The task would get '**********' as the secret
+            with pytest.raises(EncodeError):
+                task.delay(SecretModel(secret='hunter2'))
+            # The task would get the default instead of 1
+            with pytest.raises(EncodeError):
+                task.delay(exclude=ExcludeModel(value=1))
+            check.assert_not_called()
+
+            # Nothing is lost if the excluded field has its default
+            task.delay(exclude=ExcludeModel()).get()
+            check.assert_called_once_with(None, ExcludeModel())
+
+    def test_task_with_pydantic_with_subclass_of_annotated_model(self):
+        """Test that a subclass passed for its base class still raises EncodeError."""
+
+        class ArgModel(BaseModel):
+            value: int
+
+        class SubModel(ArgModel):
+            extra: int = 0
+
+        class ForbidModel(BaseModel):
+            model_config = ConfigDict(extra='forbid')
+            value: int
+
+        class SubForbidModel(ForbidModel):
+            extra: int = 0
+
+        with self.Celery() as app:
+            app.conf.task_always_eager = True
+            check = Mock()
+
+            @app.task(pydantic=True)
+            def task(arg: Optional[ArgModel] = None, forbid: Optional[ForbidModel] = None):
+                check(arg, forbid)
+
+            # The task would get an ArgModel without extra
+            with pytest.raises(EncodeError):
+                task.delay(SubModel(value=1, extra=5))
+            # Validating the dump as ForbidModel would fail on the worker
+            with pytest.raises(EncodeError):
+                task.delay(forbid=SubForbidModel(value=1))
+            check.assert_not_called()
+
+    def test_task_with_pydantic_with_strict_validation_and_models_passed_by_caller(self):
+        """Test that models strict validation rejects once dumped still raise EncodeError."""
+
+        class DatetimeModel(BaseModel):
+            value: datetime
+
+        class UUIDModel(BaseModel):
+            value: uuid.UUID
+
+        class IntModel(BaseModel):
+            value: int
+
+        moment = datetime(2024, 5, 14, tzinfo=timezone.utc)
+
+        with self.Celery() as app:
+            app.conf.task_always_eager = True
+            check = Mock()
+
+            @app.task(pydantic=True, pydantic_strict=True)
+            def task(
+                when: Optional[DatetimeModel] = None,
+                ident: Optional[UUIDModel] = None,
+                number: Optional[IntModel] = None,
+            ):
+                check(when, ident, number)
+
+            # mode='json' turns these fields into strings, which strict validation rejects
+            with pytest.raises(EncodeError):
+                task.delay(DatetimeModel(value=moment))
+            with pytest.raises(EncodeError):
+                task.delay(ident=UUIDModel(value=uuid.UUID(int=1)))
+            check.assert_not_called()
+
+            task.delay(number=IntModel(value=1)).get()
+            check.assert_called_once_with(None, None, IntModel(value=1))
+            check.reset_mock()
+
+            # The workaround from the docs
+            task.delay(DatetimeModel(value=moment).model_dump()).get()
+            check.assert_called_once_with(DatetimeModel(value=moment), None, None)
+
+    def test_task_with_pydantic_with_validator_failing_on_the_caller(self):
+        """Test that a model whose validator fails on the caller is sent as it is."""
+
+        connection = None  # only set up in worker processes
+
+        class ArgModel(BaseModel):
+            value: int
+
+            @model_validator(mode='after')
+            def check_on_worker(self, info: ValidationInfo):
+                if info.context and 'celery_app' in info.context:
+                    connection.check(self.value)
+                return self
+
+        with self.Celery() as app:
+            @app.task(pydantic=True)
+            def task(arg: ArgModel):
+                pass
+
+            arg = ArgModel(value=1)
+            with patch.object(app, 'send_task') as send_task:
+                task.delay(arg)
+            # Left to the serializer, as for tasks without pydantic=True
+            assert send_task.call_args.args[1][0] is arg
+
+            app.conf.task_always_eager = True
+            with pytest.raises(EncodeError):
+                task.delay(arg)
+
+    def test_task_with_pydantic_with_models_not_validated_by_the_task(self):
+        """Test that models for parameters the task doesn't validate as models are left alone."""
+
+        class ArgModel(BaseModel):
+            value: int
+
+        class OtherModel(BaseModel):
+            value: int
+
+        with self.Celery() as app:
+            @app.task(pydantic=True)
+            def task(
+                arg: ArgModel,
+                unannotated=None,
+                union: typing.Union[ArgModel, OtherModel, None] = None,
+                *rest,
+                **extra,
+            ):
+                pass
+
+            models = [ArgModel(value=index) for index in range(5)]
+            with patch.object(app, 'send_task') as send_task:
+                task.delay(models[0], models[1], union=models[2], extra=models[3])
+                task.delay(ArgModel(value=5), None, None, models[4])
+
+            first, second = send_task.call_args_list
+            assert first.args[1] == ({'value': 0}, models[1])
+            assert first.args[1][1] is models[1]
+            assert first.args[2] == {'union': models[2], 'extra': models[3]}
+            assert first.args[2]['union'] is models[2]
+            assert first.args[2]['extra'] is models[3]
+            assert second.args[1] == ({'value': 5}, None, None, models[4])
+            assert second.args[1][3] is models[4]
+
+    def test_task_with_pydantic_keeps_args_and_kwargs_without_models(self):
+        """Test that args and kwargs are sent as the caller passed them unless a model is dumped."""
+
+        class ArgModel(BaseModel):
+            value: int
+
+        with self.Celery() as app:
+            @app.task(pydantic=True)
+            def task(arg: Optional[ArgModel] = None, number: int = 0):
+                pass
+
+            args, kwargs = [None], {'number': 1}
+            with patch.object(app, 'send_task') as send_task:
+                task.apply_async(args, kwargs)
+                task.apply_async([ArgModel(value=1)], kwargs)
+                task.apply_async((ArgModel(value=2),), kwargs)
+
+            first, second, third = send_task.call_args_list
+            assert first.args[1] is args
+            assert first.args[2] is kwargs
+            # The type of args is kept when a model in it is dumped
+            assert second.args[1] == [{'value': 1}]
+            assert type(second.args[1]) is list
+            assert second.args[2] is kwargs
+            assert third.args[1] == ({'value': 2},)
+            assert type(third.args[1]) is tuple
+
+    def test_task_with_pydantic_with_kwargs_only_and_optional_model(self):
+        """Test models passed in kwargs only, and None for an Optional model."""
+
+        class ArgModel(BaseModel):
+            value: int
+
+        with self.Celery() as app:
+            @app.task(pydantic=True)
+            def task(arg: Optional[ArgModel] = None):
+                pass
+
+            kwargs = {'arg': None}
+            with patch.object(app, 'send_task') as send_task:
+                task.apply_async(kwargs={'arg': ArgModel(value=1)})
+                task.apply_async(kwargs=kwargs)
+                task.apply_async((None,))
+
+            first, second, third = send_task.call_args_list
+            assert first.args[1:3] == (None, {'arg': {'value': 1}})
+            assert second.args[1] is None
+            assert second.args[2] is kwargs
+            assert third.args[1:3] == ((None,), None)
+
+    def test_task_with_pydantic_with_bound_task_and_models_passed_by_caller(self):
+        """Test that models passed to a bound task are matched to the right parameters."""
+
+        class ArgModel(BaseModel):
+            value: int
+
+        with self.Celery() as app:
+            app.conf.task_always_eager = True
+            check = Mock()
+
+            @app.task(pydantic=True, bind=True)
+            def task(self, arg: ArgModel, kwarg: Optional[ArgModel] = None):
+                check(self.name, arg, kwarg)
+
+            task.delay(ArgModel(value=1), kwarg=ArgModel(value=2)).get()
+            check.assert_called_once_with(task.name, ArgModel(value=1), ArgModel(value=2))
+
+    def test_task_with_pydantic_with_string_annotations_and_models_passed_by_caller(self):
+        """Test models passed for string annotations, as with ``from __future__ import annotations``."""
+
+        class LocalModel(BaseModel):
+            value: int
+
+        with self.Celery() as app:
+            @app.task(pydantic=True)
+            def task(arg: 'StringAnnotationModel'):
+                pass
+
+            # get_type_hints() can't resolve a local class, so the task would get the dict
+            @app.task(pydantic=True)
+            def unresolved_task(arg: 'LocalModel'):
+                pass
+
+            arg = LocalModel(value=2)
+            with patch.object(app, 'send_task') as send_task:
+                task.delay(StringAnnotationModel(value=1))
+                unresolved_task.delay(arg)
+
+            first, second = send_task.call_args_list
+            assert first.args[1] == ({'value': 1},)
+            assert second.args[1][0] is arg
+
     def test_task_with_pydantic_with_pydantic_not_installed(self):
         """Test configuring a task with Pydantic when pydantic is not installed."""
 
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors t/unit/app/test_app.py
: '>>>>> End Test Output'
git checkout a5ac9c42c66c7c6d7eddca7dffd5f37712d8e1c2 -- t/integration/test_tasks.py t/unit/app/test_app.py
