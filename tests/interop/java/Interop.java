import com.fasterxml.jackson.databind.ObjectMapper;
import io.github.enpassant.jrestful.example.account.*;
import io.github.enpassant.jrestful.example.account.client.AccountRestClient;
import io.github.enpassant.jrestful.example.account.server.AccountManager;
import io.github.enpassant.jrestful.example.account.server.AccountRestServer;
import io.github.enpassant.jrestful.example.starter.VertxAuthenticate;
import io.vertx.core.Vertx;
import io.vertx.ext.web.Router;
import io.vertx.ext.web.client.WebClient;
import io.vertx.ext.web.handler.*;
import jrestful.RestApi;
import jrestful.client.ClientResult;
import jrestful.client.ClientState;
import jrestful.client.vertx.VertxRestClient;
import jrestful.server.vertx.VertxRestServer;
import java.nio.file.*;
import java.util.*;
import java.util.concurrent.*;

// Test harness only: all JRestful classes are compiled directly from the
// reference working tree, without patching or substituting their behavior.
public class Interop {
  static <T> T await(ClientResult<T> result) throws Exception {
    var done = new CompletableFuture<T>();
    result.onSuccess(done::complete).onFailure(done::completeExceptionally);
    return done.get(30, TimeUnit.SECONDS);
  }
  static void check(boolean ok, String message) {
    if (!ok) throw new AssertionError(message);
  }
  public static void main(String[] args) throws Exception {
    if (args[0].equals("decode")) {
      var api = new ObjectMapper().readValue(Path.of(args[1]).toFile(), RestApi.class);
      check(api.transition().length == 9, "API transition count");
      check(api.getMediaType("application/List[Account]+json").isPresent(), "Account list type");
      System.out.println("JAVA_DECODER_OK");
      return;
    }
    var vertx = Vertx.vertx();
    if (args[0].equals("server")) {
      try {
        var router = Router.router(vertx);
        var auth = new VertxAuthenticate(vertx);
        router.route("/auth/*").handler(ChainAuthHandler.any()
          .add(BasicAuthHandler.create(auth)).add(JWTAuthHandler.create(auth.getJwtAuth())));
        router.route().handler(BodyHandler.create());
        new AccountRestServer(new VertxRestServer(router), new AccountManager());
        vertx.deployVerticle(() -> new io.vertx.core.AbstractVerticle() {
          @Override public void start(io.vertx.core.Promise<Void> started) {
            vertx.createHttpServer().requestHandler(router).listen(Integer.parseInt(args[1]), "127.0.0.1")
              .onComplete(outcome -> {
                if (outcome.succeeded()) started.complete();
                else started.fail(outcome.cause());
              });
          }
        }, new io.vertx.core.DeploymentOptions().setInstances(Math.min(8, Runtime.getRuntime().availableProcessors())))
          .toCompletionStage().toCompletableFuture().get(30, TimeUnit.SECONDS);
        System.out.println("JAVA_SERVER_READY");
      } catch (Exception failure) {
        try {
          vertx.close().toCompletionStage().toCompletableFuture().get(5, TimeUnit.SECONDS);
        } catch (Exception closeFailure) {
          failure.addSuppressed(closeFailure);
        }
        throw failure;
      }
      return;
    }
    try {
      var client = new VertxRestClient(WebClient.create(vertx));
      if (args[0].equals("original-example")) {
        var result = await(new AccountRestClient(client).runLongExample());
        check(result.getData().name().value().equals("Chiliné Piroska"), "original example result");
        System.out.println("JAVA_ORIGINAL_EXAMPLE_OK");
        return;
      }
      Map<String, Class<?>> types = Map.of(
        "application/Account+json", Account.class, "application/Name+json", Name.class,
        "application/ChangeName+json", ChangeName.class, "application/Deposit+json", Deposit.class,
        "application/Withdraw+json", Withdraw.class);
      var root = await(client.init(args[1], () -> "Basic YWRtaW46eHh4", types));
      if (args[0].equals("capture")) {
        Files.writeString(Path.of(args[2]), new ObjectMapper().writeValueAsString(root.getData()));
        System.out.println("JAVA_FIXTURE_OK");
        return;
      }
      var accounts = await(client.head(root, "accounts"));
      var created = await(client.put(accounts, "new", new Name("Árvíztűrő tükörfúrógép"), Account.class));
      check(created.getData().balance() == 0, "initial balance");
      var funded = await(client.put(created, "deposit", new Deposit(new AccountNumber("12345678"), 3200.0), Account.class));
      check(funded.getData().balance() == 3200, "deposit");
      var withdrawn = await(client.put(funded, "withdraw", new Withdraw(new AccountNumber("87654321"), 1200.0), Account.class));
      check(withdrawn.getData().balance() == 2000, "withdraw");
      var renamed = await(client.put(withdrawn, "changeName", new Name("Teszt Elek"), Account.class));
      var renamed2 = await(client.put(renamed, "changeName", new ChangeName(new Name("Teszt Elek"), new Name("Másik Név")), Account.class));
      check(renamed2.getData().name().value().equals("Másik Név"), "typed changeName");
      var deleted = await(client.delete(renamed2, "delete", Account.class));
      check(deleted.getData().accountNumber().equals(created.getData().accountNumber()), "delete");
      System.out.println("JAVA_CLIENT_OK");
    } finally {
      vertx.close().toCompletionStage().toCompletableFuture().get(30, TimeUnit.SECONDS);
    }
  }
}
